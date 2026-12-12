#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
fingerprint.py —— Web 指纹识别（favicon hash + 响应头 + body 关键字）

只依赖标准库。favicon 的 hash 用纯 Python 实现的 MurmurHash3 x86_32，
和 `mmh3.hash()` / Shodan 的 `http.favicon.hash` 是同一个算法，装不了第三方库也能用：

    python fingerprint.py http://192.168.56.101/dvwa

输出分三块：
    1. 基础信息：状态码 / Server / X-Powered-By / 关键 Cookie / 标题
    2. favicon：mmh3 hash（可直接拿去 Shodan 搜 `http.favicon.hash:<值>`）+ md5
    3. 命中项：每条都带证据，不写“疑似”，要么有字符串要么没有

自检：
    python fingerprint.py --selftest
"""

import argparse
import base64
import hashlib
import json
import re
import struct
import sys
import urllib.error
import urllib.parse
import urllib.request

UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) fingerprint.py"

# ---------------------------------------------------------------- murmur3
def _rotl32(x, r):
    return ((x << r) | (x >> (32 - r))) & 0xFFFFFFFF


def murmur3_32(data, seed=0):
    """MurmurHash3 x86_32，返回有符号 32 位整数（和 mmh3.hash 一致）。"""
    length = len(data)
    nblocks = length // 4
    h1 = seed & 0xFFFFFFFF
    c1 = 0xCC9E2D51
    c2 = 0x1B873593

    for i in range(nblocks):
        k1 = struct.unpack_from("<I", data, i * 4)[0]
        k1 = (k1 * c1) & 0xFFFFFFFF
        k1 = _rotl32(k1, 15)
        k1 = (k1 * c2) & 0xFFFFFFFF

        h1 ^= k1
        h1 = _rotl32(h1, 13)
        h1 = (h1 * 5 + 0xE6546B64) & 0xFFFFFFFF

    tail = data[nblocks * 4:]
    k1 = 0
    if len(tail) >= 3:
        k1 ^= tail[2] << 16
    if len(tail) >= 2:
        k1 ^= tail[1] << 8
    if len(tail) >= 1:
        k1 ^= tail[0]
        k1 = (k1 * c1) & 0xFFFFFFFF
        k1 = _rotl32(k1, 15)
        k1 = (k1 * c2) & 0xFFFFFFFF
        h1 ^= k1

    h1 ^= length
    h1 ^= h1 >> 16
    h1 = (h1 * 0x85EBCA6B) & 0xFFFFFFFF
    h1 ^= h1 >> 13
    h1 = (h1 * 0xC2B2AE35) & 0xFFFFFFFF
    h1 ^= h1 >> 16

    return h1 - 0x100000000 if h1 & 0x80000000 else h1


def favicon_hash(raw):
    """Shodan 口径：先 base64（带换行），再 mmh3。"""
    b64 = base64.encodebytes(raw)
    return murmur3_32(b64)


# ---------------------------------------------------------------- 签名表
# 每条：(名称, 判定函数)  判定函数收到 dict(ctx) 返回 (bool, 证据)
# ctx = {status, headers(小写 key), body, body_lower, title, cookies:set}
def _h(ctx, name):
    return ctx["headers"].get(name, "")


SIGNATURES = [
    ("Shiro",              lambda c: ("rememberMe=deleteMe" in _h(c, "set-cookie").lower(),
                                      "Set-Cookie: rememberMe=deleteMe")),
    ("Shiro(Spring Boot)", lambda c: ("rememberme" in _h(c, "set-cookie").lower() and "whitelabel" in c["body_lower"],
                                      "rememberMe + Whitelabel")),
    ("Spring Boot",        lambda c: ("whitelabel error page" in c["body_lower"],
                                      "Whitelabel Error Page")),
    ("Spring Actuator",    lambda c: ('"activeprofiles"' in c["body_lower"] or
                                      '"_links"' in c["body_lower"] and "actuator" in c["body_lower"],
                                      "actuator JSON 特征")),
    ("Apache Tomcat",      lambda c: ("coyote" in _h(c, "server").lower() or "tomcat" in c["title"].lower(),
                                      "Server: " + _h(c, "server"))),
    ("WebLogic",           lambda c: ("weblogic" in _h(c, "server").lower() or "weblogic" in c["body_lower"],
                                      "Server/body 含 weblogic")),
    ("Struts2",            lambda c: (".action" in c["body_lower"] or "struts" in c["body_lower"],
                                      "body 含 .action / struts")),
    ("Nginx",              lambda c: ("nginx" in _h(c, "server").lower(), "Server: " + _h(c, "server"))),
    ("IIS",                lambda c: ("microsoft-iis" in _h(c, "server").lower(), "Server: " + _h(c, "server"))),
    ("PHP",                lambda c: ("php" in _h(c, "x-powered-by").lower(), "X-Powered-By: " + _h(c, "x-powered-by"))),
    ("ASP.NET",            lambda c: ("asp.net" in _h(c, "x-powered-by").lower() or
                                      "asp.net" in _h(c, "x-aspnet-version").lower(),
                                      "X-Powered-By/X-AspNet-Version")),
    ("Jenkins",            lambda c: ("jenkins" in _h(c, "x-jenkins").lower(), "X-Jenkins: " + _h(c, "x-jenkins"))),
    ("GitLab",             lambda c: ("_gitlab_session" in _h(c, "set-cookie").lower(), "_gitlab_session cookie")),
    ("DVWA",               lambda c: ("damn vulnerable web app" in c["body_lower"] or "dvwa" in c["title"].lower(),
                                      "title/body 含 DVWA")),
    ("phpMyAdmin",         lambda c: ("phpmyadmin" in c["title"].lower() or "pma_" in _h(c, "set-cookie").lower(),
                                      "title 或 pma_ cookie")),
    ("WordPress",          lambda c: ("wp-content" in c["body_lower"], "/wp-content/ 出现")),
    ("Fastjson",           lambda c: ("fastjson" in c["body_lower"] and "autotype" in c["body_lower"],
                                      "fastjson autoType 报错")),
]

TITLE_RE = re.compile(r"<title[^>]*>(.*?)</title>", re.I | re.S)
ICON_RE = re.compile(r'<link[^>]+rel=["\'][^"\']*icon[^"\']*["\'][^>]*href=["\']([^"\']+)["\']', re.I)
HEADER_KEYS = ("server", "x-powered-by", "x-aspnet-version", "x-jenkins", "via", "x-generator", "set-cookie")


def fetch(url, timeout=8.0, proxy=None):
    handlers = []
    if proxy:
        handlers.append(urllib.request.ProxyHandler({"http": proxy, "https": proxy}))
    opener = urllib.request.build_opener(*handlers)
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with opener.open(req, timeout=timeout) as r:
            return r.status, dict(r.headers), r.read(), r.geturl()
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers), e.read(), url


def analyze(url, timeout=8.0, proxy=None, get_favicon=True):
    status, headers, raw, final_url = fetch(url, timeout, proxy)
    body = raw.decode("utf-8", "replace")
    low = body.lower()
    hdr = {k.lower(): v for k, v in headers.items()}

    m = TITLE_RE.search(body)
    title = re.sub(r"\s+", " ", m.group(1)).strip() if m else ""

    ctx = {"status": status, "headers": hdr, "body": body, "body_lower": low, "title": title}
    hits = []
    for name, fn in SIGNATURES:
        try:
            ok, ev = fn(ctx)
        except Exception:
            continue
        if ok:
            hits.append({"name": name, "evidence": ev})

    info = {
        "url": url,
        "final_url": final_url,
        "status": status,
        "title": title,
        "headers": {k: hdr[k] for k in HEADER_KEYS if k in hdr},
        "hits": hits,
    }

    if get_favicon:
        icon = ICON_RE.search(body)
        icon_url = urllib.parse.urljoin(final_url, icon.group(1)) if icon else urllib.parse.urljoin(final_url, "/favicon.ico")
        try:
            fstatus, fheaders, fraw, _ = fetch(icon_url, timeout, proxy)
            if fstatus == 200 and fraw:
                info["favicon"] = {
                    "url": icon_url,
                    "size": len(fraw),
                    "mmh3": favicon_hash(fraw),
                    "md5": hashlib.md5(fraw).hexdigest(),
                }
            else:
                info["favicon"] = {"url": icon_url, "error": f"HTTP {fstatus}"}
        except Exception as e:
            info["favicon"] = {"url": icon_url, "error": str(e)}

    return info


def selftest():
    vectors = [(b"", 0), (b"foo", -156908512), (b"hello", 613153351)]
    ok = True
    for data, expect in vectors:
        got = murmur3_32(data)
        flag = "OK " if got == expect else "FAIL"
        if got != expect:
            ok = False
        print(f"[{flag}] murmur3_32({data!r}) = {got} (期望 {expect})")
    print("\nmmh3 三组标准向量全部通过" if ok else "\n有向量不匹配，实现有问题")
    return 0 if ok else 1


def main():
    p = argparse.ArgumentParser(description="Web 指纹识别（favicon mmh3 + 头 + body 关键字）")
    p.add_argument("urls", nargs="*", help="目标 URL，可多个")
    p.add_argument("--timeout", type=float, default=8.0)
    p.add_argument("--proxy", help="如 http://127.0.0.1:8080")
    p.add_argument("--no-favicon", action="store_true", help="跳过 favicon 请求")
    p.add_argument("--json", action="store_true")
    p.add_argument("--selftest", action="store_true", help="验证 murmur3 实现")
    a = p.parse_args()

    if a.selftest:
        return selftest()
    if not a.urls:
        p.error("至少给一个 URL")

    results = []
    for u in a.urls:
        if not u.startswith(("http://", "https://")):
            u = "http://" + u
        try:
            info = analyze(u, a.timeout, a.proxy, not a.no_favicon)
        except Exception as e:
            info = {"url": u, "error": str(e)}
        results.append(info)

        if a.json:
            continue
        print(f"\n=== {info.get('url')} ===")
        if "error" in info:
            print(f"  [!] 请求失败: {info['error']}")
            continue
        print(f"  状态   {info['status']}   标题 {info['title'][:60]!r}")
        for k, v in info["headers"].items():
            v1 = v if len(v) <= 70 else v[:67] + "..."
            print(f"  {k:<16} {v1}")
        fav = info.get("favicon") or {}
        if fav.get("mmh3") is not None:
            print(f"  favicon  mmh3={fav['mmh3']}  md5={fav['md5'][:12]}...  ({fav['size']} B)")
            print(f"           Shodan: http.favicon.hash:{fav['mmh3']}")
        elif fav.get("error"):
            print(f"  favicon  取不到（{fav['error']}）")
        if info["hits"]:
            print("  命中:")
            for h in info["hits"]:
                print(f"    - {h['name']:<18} 证据: {h['evidence']}")
        else:
            print("  命中: 无（没有匹配到任何签名，不代表没问题，只是没指纹）")

    if a.json:
        print(json.dumps(results, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
