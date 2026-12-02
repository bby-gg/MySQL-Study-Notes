# SQL 优化总览

> 💡 **本章核心**：索引讲的是“怎么查得快”，这一章讲的是“**怎么写才快**”。大多数优化不用改表，只改写法。

## 📚 本章笔记目录（按课程顺序）

- [x] [01. 插入数据优化](./01-插入数据优化.md) —— 批量插入、一个事务、`LOAD DATA`
- [x] [02. 主键优化](./02-主键优化.md) —— 页分裂、页合并、主键三条原则
- [x] [03. ORDER BY 优化](./03-ORDER-BY优化.md) —— 干掉 `Using filesort`
- [x] [04. GROUP BY 优化](./04-GROUP-BY优化.md) —— 干掉 `Using temporary`
- [x] [05. LIMIT 优化](./05-LIMIT优化.md) —— 深分页怎么救
- [x] [06. COUNT 优化](./06-COUNT优化.md) —— 为什么用 `COUNT(*)`
- [x] [07. UPDATE 优化](./07-UPDATE优化.md) —— WHERE 不走索引，代价有多大

## 1. 优化的顺序（先看证据，再动手）

1. 先 `EXPLAIN` 看 `type`、`key`、`Extra`，确认到底慢在哪。
2. 再决定是**加索引**还是**改写法**。
3. 一次只改一处，改完再 `EXPLAIN` 对比，别一次动三个地方。

## 2. 我的核心理解（防忘记录）

* 所有 SQL 优化最终只做两件事：**少扫行**、**少排序**。
* 少扫行靠索引，少排序靠“让索引顺序正好满足 ORDER BY / GROUP BY”。
* 判断有没有生效，**只看 `Extra` 里有没有 `Using filesort` / `Using temporary`**——小数据量差几毫秒，看跑得快不快是看不出来的。

## 3. 本章实战验证记录

*所有的 SQL 都放在 [`sql/`](./sql/01-SQL优化测试.sql) 里，一条脚本跑完。*

* [x] 在 `study` 库造 10 万行 `tb_user`
* [ ] 对比深浅分页的 `rows`
* [ ] 观察 `Using filesort` / `Using temporary` 消失前后的 `Extra`
* [ ] 在自己项目里找一条没走索引的 `UPDATE`

## 🖼️ 图解

- [两条 SQL 的 EXPLAIN：只有 Extra 不同](./images/01-filesort对比.png) —— 配 03 ORDER BY
