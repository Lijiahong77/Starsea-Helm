"""最小后台冒烟检查：默认入口与重甲屏障表面命中。

用法：python tests/smoke_check.py --godot "Godot console 可执行文件路径"
会启动 Godot 无头进程，可能更新引擎缓存/日志；不代替图形试玩。
"""
from __future__ import annotations

import argparse
from pathlib import Path
import subprocess
import sys

PROJECT = Path(__file__).resolve().parent.parent
# 每项都要求进程成功且出现对应结果；避免脚本异常时误报通过。
CHECKS = (
    ("默认主场景", "res://tests/new_launch_contract.gd", "ENTRY_FAILURES=0"),
    ("屏障命中", "res://tests/shield_surface_collision.gd", "SHIELD_SURFACE failures=0"),
)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, help="Godot 4 console 程序的完整路径")
    args = parser.parse_args()
    executable = Path(args.godot)
    if not executable.is_file():
        print(f"失败：找不到 Godot 程序：{executable}", file=sys.stderr)
        return 2

    failed = False
    for label, script, expected in CHECKS:
        print(f"\n=== {label} ===", flush=True)
        command = [str(executable), "--headless", "--path", str(PROJECT),
                   "--fixed-fps", "60", "--script", script]
        try:
            result = subprocess.run(command, stdout=subprocess.PIPE,
                                    stderr=subprocess.STDOUT, timeout=60,
                                    encoding="utf-8", errors="replace", check=False)
        except (OSError, subprocess.TimeoutExpired) as error:
            print(f"失败：无法运行或超过 60 秒：{error}", flush=True)
            failed = True
            continue
        print(result.stdout, end="" if result.stdout.endswith("\n") else "\n", flush=True)
        # 这两项无预期 ERROR；不能仅凭退出码或局部 PASS 判断成功。
        ok = result.returncode == 0 and expected in result.stdout and "ERROR:" not in result.stdout
        print(f"{label}: {'通过' if ok else '失败'}（退出码 {result.returncode}）", flush=True)
        failed |= not ok
    print("\n冒烟检查失败" if failed else "\n冒烟检查通过；图形和自然试玩未覆盖。")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
