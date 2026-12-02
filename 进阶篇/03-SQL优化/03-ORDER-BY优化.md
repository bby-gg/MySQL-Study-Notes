# 03. ORDER BY 优化

## 1. 先看有没有 `Using filesort`

* `Using filesort`：索引帮不上排序，MySQL 自己再排一遍，数据量大就慢。
* 没有它（或显示 `Using index`）：索引顺序正好满足排序，顺着读就行。

```sql
-- 索引 (name, age, status)
EXPLAIN SELECT name, age FROM tb_user WHERE name = '张三' ORDER BY age;
-- ✓ 没有 Using filesort：name 等值之后，age 天然有序

EXPLAIN SELECT name, age FROM tb_user WHERE name = '张三' ORDER BY status;
-- ✗ 出现 Using filesort：name 之后 age 还在变，status 无序
```

> 记一句：**ORDER BY 的列，要能接在 WHERE 等值列的后面，组成索引的连续前缀。**

![两条 SQL 的 EXPLAIN：只有 Extra 不同](images/01-filesort对比.png)

> 注意：`type`、`key`、`rows` 不会因为有没有 filesort 而变化，**唯一能看出区别的就是 `Extra` 里有没有 `Using filesort`**。想知道差多少时间，用 `EXPLAIN ANALYZE`（会打印实际耗时和 `Sort` 步骤）。

## 2. 小数据量看不出快慢

1000 行排序只要几毫秒，肉眼感觉不到。想把差别放大：

```sql
SELECT * FROM tb_user ORDER BY status;   -- 10 万行全表排序，慢
SELECT * FROM tb_user ORDER BY id;       -- 顺主键，快
```
