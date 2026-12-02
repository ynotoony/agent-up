#!/bin/sh
# Input: 调用方脚本环境（set -eu）与 stdin 的 JSON 行流；可选调用方 awk 主程序正文。
# Output: JSON_LINE_AWK 内联取值器（jval/jnum）与 json_line_parse 拼装执行函数。
# Pos: 内联 JSON 行解析唯一实现点（吸收触发器与健康摘要同源）；随两消费件同目录定位。

JSON_LINE_AWK='
function jval(line, key,    i, rest, j, k, c, esc) {
  i = index(line, "\"" key "\": \"")
  if (i == 0) { i = index(line, "\"" key "\": "); if (i == 0) return ""; rest = substr(line, i + length(key) + 3) }
  else { rest = substr(line, i + length(key) + 5) }
  j = 0; esc = 0
  for (k = 1; k <= length(rest); k++) {
    c = substr(rest, k, 1)
    if (c == "\\") { esc = !esc; continue }
    if (c == "\"" && !esc) { j = k; break }
    esc = 0
  }
  if (j == 0) j = length(rest) + 1
  return substr(rest, 1, j - 1)
}
function jnum(line, key,    i, rest, j, k, v) {
  i = index(line, "\"" key "\": ")
  if (i == 0) return ""
  rest = substr(line, i + length(key) + 4)
  j = index(rest, ",")
  k = index(rest, "}")
  if (j == 0 || (k != 0 && k < j)) j = k
  if (j == 0) j = length(rest) + 1
  v = substr(rest, 1, j - 1)
  gsub(/^[ \t]+|[ \t]+$/, "", v)
  return v
}
'

json_line_parse() {
  # $1=调用方 awk 主程序正文（stdin＝JSON 行流；主程序可自由使用 jval/jnum）
  LC_ALL=C awk "$JSON_LINE_AWK
$1"
}
