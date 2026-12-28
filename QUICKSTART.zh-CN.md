# MoonTableGuard 中文快速开始

导入两张表之前，先检查原始编号能否精确关联，再看去掉前导零会改变哪些关系。这两步都保留原文。结果给出记录号、列号和匹配条数，便于回到源表复核。

## 从 Mooncakes 安装

在独立的 MoonBit 项目根目录执行 `moon add Leonardo-leo-li/moon-tableguard`。在调用包的 `moon.pkg` 中加入以下导入项。如果已有导入块，将这一项合入现有块。

```moonbit
import {
  "Leonardo-leo-li/moon-tableguard" @guard,
}
```

在可执行包中运行下面的最小示例。订单表用逗号分隔，主表用制表符分隔。

```moonbit
fn main {
  let orders = @guard.parse_table("order,sku\nA,7\nB,1", ',').unwrap()
  let catalog = @guard.parse_table("id\tname\n007\tX\n001\tY\n1\tZ", '\t').unwrap()
  let changes = @guard.audit_decimal_references(orders, "sku", catalog, "id").unwrap()
  for change in changes {
    let code = change.code
    let row = change.row
    let before = change.exact_count
    let after = change.projected_count
    println("\{row} \{code} \{before}->\{after}")
  }
}
```

表头是第 1 条逻辑记录。订单 A 会新增一个误匹配，订单 B 的唯一匹配会变成两条候选。

```text
2 FALSE_MATCH 0->1
3 NEW_AMBIGUITY 1->2
```

示例只对已知有效的输入使用 `unwrap()`。处理用户文件时请先用 `match` 处理解析或表头错误。看不到新增匹配时，仍要用 `audit_table` 和 `audit_references` 检查已有的重复和缺失。

## 同一货号出现在不同门店

在本地构建的离线页选“门店不同，货号相同”，点击“载入示例”。明细的范围列为“门店”，主表为“分店”。沪、京两家店的 7 都能匹配，深店的 7 缺失。沪店的 8 和 008 在原文下不同，去零后会误匹配，京店的 008 不会混进来。两侧范围列都清空后，可再次预检，对照只按货号匹配的结果。

在本仓库执行 `moon run cmd/scoped` 可以复现同类情况。调用 [`audit_composite`](COMPOSITE.md) 时，把两侧范围列依次放在数组前面，把预演去零的编号放在最后。范围值 01 和 1 始终分开，空值和缺失单元格都不能作为有效键。该接口属于本次源码更新，旧版安装包可能尚未包含。

## 如何读报告

| 待核对的问题 | 检查办法 | 预期结果 |
| --- | --- | --- |
| 库存表有 `001`、`01`、`1` | 对主表调用 `audit_decimal_collisions` | 原文互异，预演时后两种写法各有一条碰撞提示 |
| 订单引用 `7`，目录只有 `007` | 比较精确引用和预演 | 原始引用缺失，预演提示 `FALSE_MATCH` |
| 订单引用 `1`，目录有 `001` 和 `1` | 查匹配数和新出现的主表记录 | 从 1 变成 2，`NEW_AMBIGUITY` 指向 `001` 所在记录 |
| 表头是 `note,id,price,id,id` | 指定 `id` 为键 | 第 4 列首次导致歧义，重复表头另报第 4、5 列 |

只对纯 ASCII 数字字符串模拟去前导零。全零归为 `0`。带符号、空格、小数点或全角数字的键保持原样。工具无法恢复源文件已丢失的数字，也不模拟表格软件的全部自动转换。报告仍包含位置和计数，分享前应评估这些信息是否敏感。

<a id="measurements"></a>
## 本地复验和测量

从 [GitHub 仓库](https://github.com/Leonardo-leo-li/moon-tableguard) 根目录运行。需要 MoonBit 和 Node.js 20 或更高版本。

```sh
moon test
moon test --target js
moon build --target js --release preview
node tools/check-fixture.cjs
node tools/check-preview.cjs
node tools/check-reports.cjs --measure
node tools/build-demo.cjs
node tools/check-viewer.cjs
```

打开 `_build/MoonTableGuard.html` 可以用示例数据离线操作。查看器脚本测试用模拟页面，真实浏览器需单独验证。

每种场景使用独立 Node 进程，两张表各 20,000 条数据。先用一次预热核对报告，再计时 5 次，计时范围包括解析、检查和生成报告。下表是 Windows x64、Node.js 24.24.0、MoonBit 0.1.20261218 的一次本地测量。峰值为进程的最大常驻内存，包括运行时、输入、结果和断言。不同机器、运行顺序或垃圾回收时机会影响结果。

| 输入 | 预期问题 | 耗时中位数 | 进程峰值 |
| --- | --- | ---: | ---: |
| 键全部精确匹配 | 0 | 32.89 ms | 136.0 MiB |
| 明细键均带字母前缀 | 20,000 条未知引用 | 31.31 ms | 146.2 MiB |
| 明细键均加两个前导零 | 20,000 条未知引用和 20,000 条新增误匹配 | 54.72 ms | 251.2 MiB |

六组报告断言检查表头和单元格的合成标记在正常、引号错误、表头歧义与重复键路径中是否泄漏。512 组差分检查另用逐行扫描的参考算法核对返回顺序和匹配数。这里的样本均为合成数据。
