@echo -off
cd \
if exist apidump
  rm apidump
endif
mkdir apidump
cd apidump
acpiview -s DSDT -d
acpiview -s SSDT -d
acpiview -l > list.txt
cd \
reset
