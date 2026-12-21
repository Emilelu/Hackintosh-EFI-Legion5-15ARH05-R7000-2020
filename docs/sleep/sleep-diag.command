#!/bin/sh
# sleep-diag.command — R7000 睡眠线 只读取证脚本（自动落盘到 /Volumes/Exchange/logs/）
#
# 用法（在 macOS 的终端 / DSH 里）：
#   sh "/Volumes/Exchange/sleep-diag.command"             # 睡眠前/普通快照
#   sh "/Volumes/Exchange/sleep-diag.command" --afterwake # 醒来后 1 分钟内再跑一次
#
# 只读：不改 pmset、不改 EFI、不碰磁盘。可反复跑。
# 每次运行生成 /Volumes/Exchange/logs/sleep-<mode>-<时间>/diag.txt（全量）
# 和 summary.txt（先看这个），并把最近一次目录写进 /Volumes/Exchange/logs/LATEST.txt。

set -u
VOL=$(cd "$(dirname "$0")" && pwd)
MODE=before
case "${1:-}" in
  ''|--before) MODE=before ;;
  --afterwake) MODE=afterwake ;;
  -h|--help)
    echo "用法: sh \"$0\" [--afterwake]"
    echo "  无参数   = 睡眠前/普通基线快照"
    echo "  --afterwake = 唤醒后 1 分钟内抓现场"
    echo "只读；输出自动保存到 $VOL/logs/sleep-<mode>-<时间>/"
    exit 0 ;;
  *) echo "未知参数: $1 (支持 --afterwake / --help)" >&2; exit 2 ;;
esac

STAMP=$(date +%Y%m%d-%H%M%S)
DIR="$VOL/logs/sleep-$MODE-$STAMP"
OUT="$DIR/diag.txt"
SUM="$DIR/summary.txt"
mkdir -p "$DIR" 2>/dev/null || { echo "FAIL: 无法创建 $DIR"; exit 1; }

sec() { printf '\n===== %s =====\n' "$1"; }

{
  sec "meta"
  echo "MODE=$MODE"
  echo "TS=$(date '+%Y-%m-%d %H:%M:%S %z' 2>/dev/null)"
  echo "HOST=$(hostname 2>/dev/null)"
  echo "MACOS=$(sw_vers -productVersion 2>/dev/null) BUILD=$(sw_vers -buildVersion 2>/dev/null)"
  echo "MODEL=$(sysctl -n hw.model 2>/dev/null)"
  echo "CPU=$(sysctl -n machdep.cpu.brand_string 2>/dev/null)"
  echo "UPTIME=$(uptime 2>/dev/null)"
  echo "WHO=$(id 2>&1)"
  echo "CSR=$(csrutil status 2>&1)"
  echo "BOOTARGS=$(nvram boot-args 2>/dev/null | tr '\n' ' ')"
  echo "KERNBOOTARGS=$(sysctl -n kern.bootargs 2>/dev/null)"

  sec "pmset 现状（custom / live / sched）"
  pmset -g custom 2>&1
  echo '--- live ---'
  pmset -g live 2>&1
  echo '--- sched ---'
  pmset -g sched 2>&1

  sec "pmset 防睡眠占用（assertions）"
  pmset -g assertions 2>&1 | head -100

  sec "睡眠事件（pmset -g log，过滤后 last 200）"
  pmset -g log 2>/dev/null | grep -E 'Sleep|Wake|DarkWake|Failure|standby|hibernate' | tail -200

  sec "唤醒原因（pmset -g log）"
  pmset -g log 2>/dev/null | grep -E 'Wake reason|Wake from|DarkWake' | tail -60

  sec "SLPM 探针（SSDT-PTSWAK 是否加载）"
  ioreg -p IOACPIPlane -l -w0 -n SLPM 2>/dev/null | head -20
  echo '--- 上面为空 = 未加载 ---'

  sec "ACPI 关键设备"
  ioreg -p IOACPIPlane -l -w0 2>/dev/null | grep -E 'o (SLPM|XHC0|XHC1|RHUB|LID0|PWRB|ADP0|EC0|PEGP) ' | head -30

  sec "kext（NVIDIA / nullmoth / TSC / xhci）"
  kmutil showloaded --list-only 2>/dev/null | grep -iE 'nvidia|nullmoth|nvrm|nvaccel|nvfb|nmhda|whatevergreen|forged|amdxhci' || true

  sec "nvrm-pm / 驱动属性"
  ioreg -l -w0 2>/dev/null | grep -E '"(nvrm-pm|nvrm-bars|nvrm-display)"' | head -20

  sec "nvrm / nvaccel sysctl"
  for k in debug.nvrm_pm_waited debug.nvaccel_vm_sticky debug.nvaccel_vm_parked debug.nvaccel_vm_unparked debug.nvrm_isr_count debug.nvrm_isr_handled; do
    printf '%s = ' "$k"; sysctl -n "$k" 2>/dev/null || echo '(无)'
  done

  sec "内核日志 NVRM 睡眠唤醒关键字（最近 2h）"
  log show --last 2h --predicate 'process == "kernel"' --style compact 2>/dev/null | grep -E 'NVRM-xnu|NVRM-fb|nvrm-pm|PreserveVideoMemory|system wake|VRAM save' | tail -120

  sec "内核日志 NVRM 报错/超时（最近 2h）"
  log show --last 2h --predicate 'process == "kernel"' --style compact 2>/dev/null | grep -E 'NVKMS|NVAccel|nvEvoMakeRoom|REFUSED|timeout|resume failed|lost' | tail -60

  sec "显示器"
  system_profiler SPDisplaysDataType 2>/dev/null | head -60

  sec "崩溃报告（最近）"
  ls -lt /Library/Logs/DiagnosticReports 2>/dev/null | head -20
} > "$OUT" 2>&1

# summary：给接手 agent 先看的几行（从本次输出里抠；没有的信息标 absent）
NVPM=$(ioreg -l -w0 2>/dev/null | grep -E '"nvrm-pm"' | head -1 | sed 's/^[[:space:]]*//')
if [ -n "$(ioreg -p IOACPIPlane -l -w0 -n SLPM 2>/dev/null)" ]; then SLPM=present; else SLPM=absent; fi
{
  echo '== sleep-diag summary =='
  echo "MODE=$MODE"
  echo "DIR=$DIR"
  echo "MACOS=$(sw_vers -productVersion 2>/dev/null) ($(sw_vers -buildVersion 2>/dev/null))"
  echo "MODEL=$(sysctl -n hw.model 2>/dev/null)"
  echo "BOOTARGS=$(nvram boot-args 2>/dev/null | tr '\n' ' ')"
  echo "NVRM_PM=$NVPM"
  echo "SLPM=$SLPM"
  echo '-- 最近睡眠事件（tail -12）--'
  pmset -g log 2>/dev/null | grep -E 'Sleep|Wake|DarkWake|Failure' | tail -12
  echo '-- assertion 里防睡眠的 --'
  pmset -g assertions 2>/dev/null | grep -E 'PreventUserIdleSystemSleep|PreventSystemSleep' | head -8
} > "$SUM" 2>&1

printf '%s\n' "$DIR" > "$VOL/logs/LATEST.txt" 2>/dev/null
printf '%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$MODE" "$DIR" >> "$VOL/logs/sleep-diag-index.txt" 2>/dev/null
sync 2>/dev/null || true

echo "== sleep-diag 已保存 =="
echo "MODE=$MODE  DIR=$DIR"
echo "--- summary.txt ---"
cat "$SUM" 2>/dev/null
echo "--- 结束。完整日志: $OUT ---"
exit 0