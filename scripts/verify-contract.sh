#!/bin/sh
# verify-contract.sh - 结构化验收谓词执行器
# 严格校验对象数组字段后，逐条执行 check 并比对 expect 或 expect_exit。
# 普通任务禁止空 verification；纯记录任务必须显式 record_only.reason + verification=N/A。
# JSON 解析唯一引擎＝同目录 json-validator.py（票 318：外部 JSON 解释器依赖移除；
# 安装闭包同目录定位，python3 或引擎缺失即 fail-closed 非零退出，不静默降级）。
set -eu

# 用法检查
if [ $# -lt 1 ]; then
  echo "用法: $0 <ticket-file.json>" >&2
  echo "示例: $0 facts/requirements/tickets/165-workflow-schema-v2.json" >&2
  exit 2
fi

ticket_file="$1"

if [ ! -f "$ticket_file" ]; then
  echo "错误: 文件不存在 $ticket_file" >&2
  exit 1
fi

# 依赖检查（票 318：外部 JSON 解释器依赖移除，唯一 JSON 引擎 json-validator.py
# 安装闭包定位；与 ticket-ops.sh 同款口径——同目录定位，缺失 fail-closed）
if ! command -v python3 >/dev/null 2>&1; then
  echo "错误: 需要 python3（JSON 引擎 json-validator.py 运行依赖）" >&2
  exit 1
fi
_self_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd) || exit 1
engine="${_self_dir}/json-validator.py"
if [ ! -f "$engine" ]; then
  echo "错误: json-validator.py 不存在（安装闭包缺失）: ${engine}——运行时依赖只认脚本同目录，缺失即安装不到位" >&2
  exit 1
fi

# JSON and record-only metadata are checked without scalar coercion.
top_type=$(python3 "$engine" json type "$ticket_file" '') || top_type=''
if [ "$top_type" != object ]; then
  echo '错误: ticket JSON 顶层必须是 object' >&2
  exit 1
fi

ro_rc=0
ro_reason=$(python3 "$engine" ticket-check record-only "$ticket_file") || ro_rc=$?
case $ro_rc in
  0)
    echo "verify-contract: PASS（纯记录例外：${ro_reason}）"
    exit 0
    ;;
  1)
    echo '错误: record_only 必须恰为含非空字符串 reason 的对象，并与 verification: "N/A" 配套' >&2
    exit 1
    ;;
  3)
    ;;  # 无 record_only：走普通任务校验
  *)
    echo '错误: record_only 判读失败（输入不可读或非合法 JSON；fail-closed）' >&2
    exit 1
    ;;
esac

vv_rc=0
verdict=$(python3 "$engine" ticket-check verification "$ticket_file") || vv_rc=$?
if [ "$vv_rc" -ne 0 ]; then
  echo '错误: verification 结构判读失败（输入不可读或非合法 JSON；fail-closed）' >&2
  exit 1
fi

case $verdict in
  missing|null)
    echo '错误: 普通任务必须提供 verification；纯记录任务须显式 record_only.reason + verification: "N/A"' >&2
    exit 1
    ;;
  string-na)
    echo '错误: verification: "N/A" 必须同时声明 record_only.reason' >&2
    exit 1
    ;;
  string-legacy)
    echo '错误: 存量字符串 verification 不是可执行谓词；不得按 shell 命令执行' >&2
    exit 1
    ;;
  array-empty)
    echo '错误: 普通任务禁止空 verification；纯记录请显式 record_only.reason + verification: N/A' >&2
    exit 1
    ;;
  array-strings-blank)
    echo '错误: legacy verification 字符串数组含非字符串或空白项' >&2
    exit 1
    ;;
  array-strings-legacy)
    echo '错误: legacy verification 字符串数组是散文谓词，不可由此执行器运行' >&2
    exit 1
    ;;
  array-mixed)
    echo '错误: verification 数组不得混用字符串与对象' >&2
    exit 1
    ;;
  boolean|number|object)
    echo "错误: verification 必须是对象数组（当前类型: ${verdict}）" >&2
    exit 1
    ;;
  objects-ok)
    ;;
  objects-bad)
    echo '错误: verification 对象含未知字段、缺失/错误类型字段，或 expect 与 expect_exit 不合约束' >&2
    exit 1
    ;;
  *)
    echo '错误: verification 结构判读失败（引擎裁决不可识别；fail-closed）' >&2
    exit 1
    ;;
esac

verification_count=$(python3 "$engine" json len "$ticket_file" verification)

# 逐条执行验证
all_pass=true
i=0
while [ $i -lt "$verification_count" ]; do
  name=$(python3 "$engine" json get "$ticket_file" "verification.$i.name")
  check=$(python3 "$engine" json get "$ticket_file" "verification.$i.check")
  hee_rc=0
  python3 "$engine" json type "$ticket_file" "verification.$i.expect_exit" >/dev/null 2>&1 || hee_rc=$?
  if [ "$hee_rc" -eq 0 ]; then
    has_expect_exit=true
  else
    has_expect_exit=false
  fi
  expect=$(python3 "$engine" json get "$ticket_file" "verification.$i.expect" '')
  expect_exit=$(python3 "$engine" json get "$ticket_file" "verification.$i.expect_exit" '')

  echo "验证 $((i + 1))/$verification_count: $name"

  # 执行 check 命令（捕获输出与退出码）
  set +e
  actual_output=$(sh -c "$check" 2>&1)
  actual_exit=$?
  set -e

  # 比对 expect_exit（如果有）
  if [ "$has_expect_exit" = true ]; then
    if [ "$actual_exit" -eq "$expect_exit" ]; then
      echo "  PASS"
    else
      echo "  FAIL（期望退出码 ${expect_exit}，实际 ${actual_exit}）"
      all_pass=false
    fi
  # 比对 expect（输出内容）
  elif [ -n "$expect" ]; then
    # 去除引号（引擎输出的字符串已原样，保留 strip 兼容带引号字面量）
    expect_clean=$(echo "$expect" | sed 's/^"\(.*\)"$/\1/')
    # 规范化空白（精确匹配策略）：移除所有空白符（包括换行），适配 JSON 格式输出
    actual_normalized=$(echo "$actual_output" | tr -d ' \t\n\r')
    expect_normalized=$(echo "$expect_clean" | tr -d ' \t\n\r')

    if [ "$actual_normalized" = "$expect_normalized" ]; then
      echo "  PASS"
    else
      # fallback: 尾行匹配（适配 command && echo PASS 格式）
      actual_last_line=$(echo "$actual_output" | tail -1)
      if [ "$actual_last_line" = "$expect_clean" ]; then
        echo "  PASS"
      else
        echo "  FAIL"
        echo "    期望: $expect_clean"
        echo "    实际: $actual_output"
        all_pass=false
      fi
    fi
  else
    # 缺少断言字段
    echo "  FAIL（缺少 expect 或 expect_exit 字段）"
    all_pass=false
  fi

  i=$((i + 1))
done

# 汇总
if [ "$all_pass" = true ]; then
  echo "verify-contract: 全部通过 ($verification_count/$verification_count)"
  exit 0
else
  echo "verify-contract: 存在失败项"
  exit 1
fi
