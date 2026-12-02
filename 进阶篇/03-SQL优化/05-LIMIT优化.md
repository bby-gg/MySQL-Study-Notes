# 05. LIMIT 优化

## 1. 深分页为什么慢

```sql
-- ✗ 为了返回 10 行，前面 10 万行全扫了一遍再丢掉
SELECT * FROM tb_user LIMIT 100000, 10;
```

`LIMIT` 只管“返回几条”，前面那 10 万行照样要读、要过滤，读完再扔。偏移量越大，白扫的越多。

## 2. 两种救法

```sql
-- ✓ 先按覆盖索引拿到这 10 个主键，再回表取整行（延迟关联）
SELECT t.* FROM tb_user t
JOIN (SELECT id FROM tb_user ORDER BY id LIMIT 100000, 10) x ON t.id = x.id;

-- ✓ 游标分页：记住上一页最后一个 id，从它之后取
SELECT * FROM tb_user WHERE id > 100000 ORDER BY id LIMIT 10;
```

> 游标分页业务上更干净，但要前端配合传“上一页最后一个 id”，知道有这回事就行。

## 3. 注意

`LIMIT` 的优化只在**排序字段有索引**时成立；没有索引时，子查询里照样会 filesort，白忙一场。
