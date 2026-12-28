#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
apply_replacements.py —— 按清单对文本文件做定点替换，每处必须恰好命中一次

只依赖标准库。用法：

    python scripts/apply_replacements.py 清单.json

清单是一个 JSON 列表，每项三个键：

    file  目标文件路径
    old   要被替换的原文，必须恰好出现 1 次
    new   替换成的内容

全部校验通过才写入：任何一处命中 0 次或多次，所有文件都不动，脚本以非零状态退出。
文件按 UTF-8、原样换行读写。用在「改 PROGRESS.md 里某一句、改 README 里某一行」这类活上，
比手工逐处编辑稳，漏改、错改都会被挡下来。
"""
import io
import json
import sys
from collections import OrderedDict


def main(argv):
    if len(argv) != 2:
        sys.stdout.write(__doc__)
        return 2
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass

    with io.open(argv[1], encoding="utf-8") as f:
        items = json.load(f)

    if not isinstance(items, list):
        sys.stdout.write("清单必须是一个 JSON 列表，每一项是含 file、old、new 三个键的对象\n")
        return 2
    for i, item in enumerate(items, 1):
        if not isinstance(item, dict) or not all(k in item for k in ("file", "old", "new")):
            sys.stdout.write("清单第 %d 项不对：每一项都要有 file、old、new 三个键\n" % i)
            return 2

    groups = OrderedDict()
    for item in items:
        groups.setdefault(item["file"], []).append((item["old"], item["new"]))

    bad = False
    pending = []
    for path, reps in groups.items():
        s = io.open(path, encoding="utf-8", newline="").read()
        ok = True
        for i, (old, new) in enumerate(reps, 1):
            n = s.count(old)
            if n != 1:
                sys.stdout.write("%s：第 %d 处命中 %d 次，应为 1\n" % (path, i, n))
                ok = False
        if ok:
            pending.append((path, s, reps))
        else:
            sys.stdout.write("%s：未写入\n" % path)
            bad = True

    if bad:
        sys.stdout.write("有命中数不对的地方，所有文件都没动\n")
        return 1

    for path, s, reps in pending:
        for old, new in reps:
            s = s.replace(old, new)
        io.open(path, "w", encoding="utf-8", newline="").write(s)
        sys.stdout.write("%s：%d 处已改\n" % (path, len(reps)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
