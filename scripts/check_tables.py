#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
check_tables.py —— 核对 Markdown 文件里每个表格的列数是否一致

只依赖标准库。用法：

    python scripts/check_tables.py 文件1.md 文件2.md ...

规则：
  1. 行内代码片段（反引号里）的竖线不算分隔符；
  2. 围栏代码块里的内容不检查；
  3. 一个表格块里各行的列数必须相同，否则逐个列出，并以非零状态退出。

收工前对当天写过的 Markdown 跑一遍，免得表格少一列、多一列。
"""
import io
import os
import sys


def count_cells(line):
    """返回这一行的表格列数；不是表格行就返回 None。"""
    parts = line.split("`")
    cleaned = "`".join(p if i % 2 == 0 else p.replace("|", "") for i, p in enumerate(parts))
    stripped = cleaned.strip()
    if not stripped.startswith("|"):
        return None
    if stripped.endswith("|"):
        return stripped.count("|") - 1
    return stripped.count("|")


def check(path):
    """返回 (表格块数, 问题列表)，每个问题是 (起始行号, 各行列数)。"""
    lines = io.open(path, encoding="utf-8").read().split("\n")
    in_code = False
    block = []
    start = 0
    problems = []
    blocks = 0

    def flush():
        nonlocal blocks
        if len(block) >= 2:
            blocks += 1
            counts = [count_cells(l) for _, l in block]
            if len(set(counts)) != 1:
                problems.append((start, counts))
        del block[:]

    for idx, line in enumerate(lines, 1):
        if line.lstrip().startswith("```"):
            flush()
            in_code = not in_code
            continue
        if in_code:
            continue
        if count_cells(line) is not None:
            if not block:
                start = idx
            block.append((idx, line))
        else:
            flush()
    flush()
    return blocks, problems


def main(argv):
    if len(argv) < 2:
        sys.stdout.write(__doc__)
        return 2
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass

    bad = False
    total = 0
    for path in argv[1:]:
        blocks, problems = check(path)
        total += blocks
        name = os.path.basename(path)
        if problems:
            bad = True
            for start, counts in problems:
                sys.stdout.write("%s：第 %d 行起的表格列数不一致，各行列数 %s\n" % (name, start, counts))
        else:
            sys.stdout.write("%s：%d 个表格块，列数一致\n" % (name, blocks))

    if bad:
        sys.stdout.write("有不一致的表格\n")
        return 1
    sys.stdout.write("共 %d 个文件、%d 个表格块，全部一致\n" % (len(argv) - 1, total))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
