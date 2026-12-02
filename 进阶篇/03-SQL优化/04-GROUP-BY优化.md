# 04. GROUP BY 优化

和 ORDER BY 一个道理：分组列如果能按索引顺序读，就不用额外建临时表。

## 1. 看有没有 `Using temporary`

```sql
EXPLAIN SELECT status, COUNT(*) FROM tb_user GROUP BY status;
-- 没有 status 索引时，通常出现 Using temporary; Using filesort
```

* `Using temporary`：分组要建临时表，数据量大时开销明显。
* 给分组列建索引后，临时表通常就消失了。

```sql
CREATE INDEX idx_status ON tb_user(status);
EXPLAIN SELECT status, COUNT(*) FROM tb_user GROUP BY status;
-- 再看一次 Extra，对比变化
```

> ⚠️ 测之前先 `SHOW INDEX FROM tb_user` 看一眼。`status` 上已经有索引的话，你测的“建索引前”其实已经在用索引了，两次输出当然一样。

## 2. 版本差异

MySQL 5.7 及以前，`GROUP BY` 会隐式排序；8.0 去掉了这个隐式排序，行为更符合直觉。
