# -*- coding: utf-8 -*-
"""团队监控数据体检脚本。

把所有 ``*.formatted.jx3dat`` 复制成 ASCII 临时文件名，用仓库自带的 lua.exe
真正加载成 table 后逐条导出，再由 Python 做规则检查，避免中文路径与 GBK 编码干扰。

用法（仓库根目录）::

    python "!src-dist/scripts/audit_teamdata.py"
    python "!src-dist/scripts/audit_teamdata.py" --strict

检查项:
  结构 / 空数据 / 重复ID / 非法事件 / 缺ID / 编号 / 倒计时 / 空内容  —— 结构性问题
  重复喊话                                                      —— 提示，不阻断

``--strict`` 下存在结构性问题时退出码为 1，供 CI 使用。
报告写入 ``!src-dist/.test/audit_report.txt``（该目录被 git 忽略）。
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
from collections import defaultdict

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LUA = os.path.join(ROOT, "!src-dist", "bin", "lua.exe")
SKIP_TOP = {"!src-dist", "datadiff", "xlsxdiff", "素材", "output", ".git", ".venv"}

SECTS = ["BUFF", "DEBUFF", "CASTING", "NPC", "DOODAD", "CHAT", "TALK"]
VALID_FLAGS = {
    "BUFF": {1, 2},
    "DEBUFF": {1, 2},
    "CASTING": {8, 9},
    "NPC": {3, 4, 5, 6, 7, 11, 12, 13, 16},
    "DOODAD": {17, 18, 19},
    "CHAT": {10, 14, 20},
    "TALK": {10, 14, 20},
}
NEED_ID = {"BUFF", "DEBUFF", "CASTING", "NPC", "DOODAD"}
ADVISORY = {"重复喊话"}

DUMP_LUA = r'''
local listPath = arg[1]
local function esc(s)
  if type(s) ~= "string" then return "" end
  return (s:gsub("[\r\n\t|]", " "))
end
-- nTime accepts a number (seconds) or a segmented string like "60,text;62,text"
local function cdfmt(cd)
  local v = tostring(cd.nTime)
  v = v:gsub("[\r\n\t|]", " "):gsub("[,;]", "/")
  return type(cd.nTime) .. "=" .. v
end
local files = {}
for line in io.lines(listPath) do
  if #line > 0 then files[#files+1] = line end
end
local SECTS = {"BUFF","DEBUFF","CASTING","NPC","DOODAD","CHAT","TALK"}
for _, name in ipairs(files) do
  local chunk, err = loadfile(name)
  if not chunk then
    print(name .. "\tLOADERR\t" .. esc(err))
  else
    local ok, db = pcall(chunk)
    if not ok then
      print(name .. "\tRUNERR\t" .. esc(db))
    else
      local meta = db.__meta or {}
      print(string.format("%s\tMETA\t%s\t%s", name, tostring(meta.szAuthor or ""), tostring(meta.nTimeStamp or "")))
      for _, sect in ipairs(SECTS) do
        local t = db[sect]
        if type(t) == "table" then
          for key, list in pairs(t) do
            if type(list) ~= "table" then
              print(string.format("%s\tBADLIST\t%s\t%s", name, sect, tostring(key)))
            else
              for i, e in ipairs(list) do
                if type(e) ~= "table" then
                  print(string.format("%s\tBADENTRY\t%s\t%s\t%d", name, sect, tostring(key), i))
                else
                  local flags = {}
                  for k in pairs(e) do if type(k) == "number" then flags[#flags+1] = k end end
                  table.sort(flags)
                  local cdKeys, cdTimes = {}, {}
                  for _, cd in ipairs(e.tCountdown or {}) do
                    cdKeys[#cdKeys+1] = esc(cd.key)
                    cdTimes[#cdTimes+1] = cdfmt(cd)
                  end
                  print(table.concat({
                    name, "ENTRY", sect, tostring(key), tostring(i),
                    tostring(e.dwID or ""), tostring(e.nLevel or ""), tostring(e.nIcon or ""),
                    table.concat(flags, ","), table.concat(cdKeys, ","), table.concat(cdTimes, ","),
                    tostring(#(e.tCountdown or {})), esc(e.szName or ""), esc(e.szContent or ""), esc(e.szNote or "")
                  }, "\t"))
                end
              end
            end
          end
        end
      end
    end
  end
end
'''


def collect_files():
    out = []
    for dp, dn, fn in os.walk(ROOT):
        parts = os.path.relpath(dp, ROOT).split(os.sep)
        if parts[0] in SKIP_TOP or parts[0] == ".":
            continue
        for f in fn:
            if f.endswith(".formatted.jx3dat"):
                out.append(os.path.join(dp, f))
    return sorted(out)


def run_lua(files):
    work = tempfile.mkdtemp(prefix="jx3audit_")
    try:
        mapping = {}
        for i, path in enumerate(files):
            alias = "f%04d.jx3dat" % i
            shutil.copyfile(path, os.path.join(work, alias))
            mapping[alias] = path
        listing = os.path.join(work, "list.txt")
        with open(listing, "w", encoding="ascii", newline="\n") as fh:
            for alias in sorted(mapping):
                fh.write(alias + "\n")
        lua_src = os.path.join(work, "dump.lua")
        with open(lua_src, "w", encoding="ascii") as fh:
            fh.write(DUMP_LUA)
        proc = subprocess.run([LUA, lua_src, listing], capture_output=True, cwd=work)
        return (mapping,
                proc.stdout.decode("gbk", errors="replace").splitlines(),
                proc.stderr.decode("gbk", errors="replace"))
    finally:
        shutil.rmtree(work, ignore_errors=True)


def parse(lines, mapping):
    files = {}
    for line in lines:
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        path = mapping.get(parts[0])
        if path is None:
            continue
        rec = files.setdefault(path, {"entries": [], "issues": [], "meta": {}})
        kind = parts[1]
        if kind in ("LOADERR", "RUNERR"):
            rec["issues"].append(parts[2] if len(parts) > 2 else kind)
        elif kind == "META":
            rec["meta"] = {"author": parts[2], "ts": parts[3] if len(parts) > 3 else ""}
        elif kind in ("BADLIST", "BADENTRY"):
            rec["issues"].append("结构异常 %s %s" % (parts[2], parts[3] if len(parts) > 3 else ""))
        elif kind == "ENTRY":
            rec["entries"].append({
                "sect": parts[2], "map": parts[3], "idx": parts[4],
                "dwID": parts[5], "level": parts[6], "icon": parts[7],
                "flags": [int(x) for x in parts[8].split(",") if x],
                "cdkeys": [x for x in parts[9].split(",") if x],
                "cdtimes": [x for x in parts[10].split(",") if x],
                "ncd": int(parts[11] or 0),
                "name": parts[12] if len(parts) > 12 else "",
                "content": parts[13] if len(parts) > 13 else "",
                "note": parts[14] if len(parts) > 14 else "",
            })
    return files


def num(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return None


def cd_bad(item):
    """计时条 nTime 是否合法。

    合法写法有两种：数字秒数（如 ``60``），以及分段字符串
    （如 ``"60,喊话A;62,喊话B"``，以秒数开头）。其余类型或写法都算问题。
    """
    typ, _, val = item.partition("=")
    if typ == "number":
        return num(val) is None
    if typ == "string":
        return re.match(r"^\s*-?\d", val) is None
    return True


def audit(files):
    report = []
    stats = defaultdict(int)

    def add(rel, cat, msg):
        stats[cat] += 1
        report.append((rel, cat, msg))

    for path, rec in sorted(files.items()):
        rel = os.path.relpath(path, ROOT)
        entries = rec["entries"]
        stats["files"] += 1
        stats["entries"] += len(entries)
        for msg in rec["issues"]:
            add(rel, "结构", msg)
        if not entries:
            add(rel, "空数据", "文件加载后没有任何监控条目")

        seen = defaultdict(int)
        for e in entries:
            if e["sect"] in NEED_ID and e["dwID"]:
                seen[(e["sect"], e["map"], e["dwID"], e["level"])] += 1
        for key, n in seen.items():
            if n > 1:
                add(rel, "重复ID", "%s dwID=%s 等级=%s 同组出现 %d 次" % (key[0], key[2], key[3], n))

        seen2 = defaultdict(int)
        for e in entries:
            if e["sect"] in ("CHAT", "TALK") and e["content"]:
                seen2[(e["sect"], e["map"], e["content"])] += 1
        for key, n in seen2.items():
            if n > 1:
                add(rel, "重复喊话", "%s 地图组 %s 内容重复 %d 次：%s" % (key[0], key[1], n, key[2][:40]))

        for e in entries:
            sect = e["sect"]
            tag = "%s[%s]#%s" % (sect, e["map"], e["idx"])
            bad = [f for f in e["flags"] if f not in VALID_FLAGS.get(sect, set())]
            if bad:
                add(rel, "非法事件", "%s 使用了 %s 不支持的事件下标 %s" % (tag, sect, ",".join(map(str, bad))))
            if sect in NEED_ID and not e["dwID"]:
                add(rel, "缺ID", "%s 缺少 dwID" % tag)
            for field, label in (("dwID", "dwID"), ("icon", "nIcon"), ("level", "nLevel")):
                val = num(e[field])
                if val is not None and val <= 0 and not (field == "level" and val == 0):
                    add(rel, "编号", "%s %s=%s 不是正整数" % (tag, label, val))
            if e["ncd"]:
                # 同一条目里 key 重复是正常写法：获得用 nClass=1、失去用 nClass=2 共用一条 key
                if any(not k for k in e["cdkeys"]):
                    add(rel, "倒计时", "%s 有计时条未设置 key" % tag)
                if any(cd_bad(t) for t in e["cdtimes"]):
                    add(rel, "倒计时", "%s 有计时条 nTime 既不是秒数也不是分段计时" % tag)
            if sect in ("CHAT", "TALK") and not e["content"]:
                add(rel, "空内容", "%s 喊话内容为空" % tag)
    return report, stats


def main():
    parser = argparse.ArgumentParser(description="团队监控数据体检")
    parser.add_argument("--strict", action="store_true", help="存在结构性问题时以退出码 1 结束")
    args = parser.parse_args()

    files = collect_files()
    mapping, lines, err = run_lua(files)
    data = parse(lines, mapping)
    report, stats = audit(data)

    out = os.path.join(ROOT, "!src-dist", ".test", "audit_report.txt")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    cats = {k: v for k, v in stats.items() if k not in ("files", "entries")}
    severe = sum(v for k, v in cats.items() if k not in ADVISORY)
    with open(out, "w", encoding="utf-8") as fh:
        fh.write("文件 %d 个，监控条目 %d 条\n" % (stats["files"], stats["entries"]))
        fh.write("问题汇总: " + (", ".join("%s=%d" % kv for kv in sorted(cats.items())) or "无") + "\n")
        if err:
            fh.write("lua stderr: " + err[:800] + "\n")
        cur = None
        for rel, cat, msg in report:
            if rel != cur:
                fh.write("\n== %s\n" % rel)
                cur = rel
            fh.write("  [%s] %s\n" % (cat, msg))

    print("文件 %d 个，条目 %d 条" % (stats["files"], stats["entries"]))
    print("问题汇总: " + (", ".join("%s=%d" % kv for kv in sorted(cats.items())) or "无"))
    print("报告: " + out)
    if severe:
        print("结构性问题 %d 处，详见报告。" % severe)
    if args.strict and severe:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
