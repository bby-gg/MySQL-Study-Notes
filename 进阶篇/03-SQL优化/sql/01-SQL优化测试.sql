USE study;

/* =====================================================================
   01 - SQL 优化测试（基础版）
   一节对应一篇笔记：
     01 插入数据 / 02 主键 / 03 ORDER BY / 04 GROUP BY
     05 LIMIT / 06 COUNT / 07 UPDATE

   ⚠️ 本文件会 DROP TABLE tb_user 重建，和 02-索引/sql/04 用的是同名表，
      两个脚本各自独立跑，别同时执行。

   ⚠️ 开头特意只建 idx_name_age_status，不建 idx_status，
      留给第 04 节做“建索引前 / 建索引后”的对比。
   ===================================================================== */

-- 0. 准备：建表 + 造 10 万行
DROP TABLE IF EXISTS tb_user;

CREATE TABLE tb_user (
    id      INT AUTO_INCREMENT PRIMARY KEY,
    name    VARCHAR(50) NOT NULL,
    age     INT NOT NULL,
    status  VARCHAR(10) NOT NULL,
    phone   VARCHAR(11)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

SET @n := 0;
INSERT INTO tb_user (name, age, status, phone)
SELECT
    CASE WHEN seq % 100 = 0 THEN '张三' ELSE CONCAT('用户', seq) END AS name,
    18 + (seq % 50)                                                 AS age,
    CAST(1 + (seq % 3) AS CHAR)                                     AS status,
    CONCAT('138', LPAD(seq, 8, '0'))                                AS phone
FROM (
    SELECT @n := @n + 1 AS seq
    FROM information_schema.columns a, information_schema.columns b
    LIMIT 100000
) t;

SELECT COUNT(*) AS 数据量 FROM tb_user;

CREATE INDEX idx_name_age_status ON tb_user(name, age, status);


/* =====================================================================
   01 插入数据优化
   ===================================================================== */

-- ✓ 批量插入：一条 SQL 插多行
INSERT INTO tb_user (name, age, status, phone)
VALUES ('赵六', 23, '1', '13900000001'),
       ('孙七', 24, '2', '13900000002'),
       ('周八', 25, '3', '13900000003');

-- ✓ 多条 INSERT 包进一个事务，减少提交次数
START TRANSACTION;
INSERT INTO tb_user (name, age, status, phone) VALUES ('吴九', 26, '1', '13900000004');
INSERT INTO tb_user (name, age, status, phone) VALUES ('郑十', 27, '2', '13900000005');
COMMIT;

-- 大批量导入用 LOAD DATA（路径换成自己的；MySQL 默认 local_infile 是关的）
-- LOAD DATA LOCAL INFILE 'D:/data/tb_user.csv'
-- INTO TABLE tb_user
-- FIELDS TERMINATED BY ','
-- LINES TERMINATED BY '\n';


/* =====================================================================
   02 主键优化：自增 vs 随机
   ===================================================================== */

-- ✓ 自增主键：永远追加在最后一页，几乎不触发页分裂
CREATE TABLE t_seq (
    id   INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(50)
) ENGINE = InnoDB;

SET @m := 0;
INSERT INTO t_seq (name)
SELECT CONCAT('用户', seq) FROM (
    SELECT @m := @m + 1 AS seq
    FROM information_schema.columns a, information_schema.columns b
    LIMIT 5000
) x;

-- ✗ 随机主键（UUID）：插入位置到处跳，容易页分裂
CREATE TABLE t_uuid (
    id   CHAR(36) PRIMARY KEY,
    name VARCHAR(50)
) ENGINE = InnoDB;

INSERT INTO t_uuid (id, name)
SELECT UUID(), CONCAT('用户', seq) FROM (
    SELECT @m := @m + 1 AS seq
    FROM information_schema.columns a, information_schema.columns b
    LIMIT 5000
) x;

SELECT COUNT(*) AS 自增行数 FROM t_seq;
SELECT COUNT(*) AS UUID行数 FROM t_uuid;

-- 想量插入耗时（可选，8.0 上还能用）：
-- SET profiling = 1;
-- 分别重跑上面两条 INSERT，然后 SHOW PROFILES 看 Duration 列对比

-- 不需要就清理掉：
-- DROP TABLE t_seq;
-- DROP TABLE t_uuid;


/* =====================================================================
   03 ORDER BY 优化：只看 Extra 有没有 Using filesort
   ===================================================================== */

-- ✓ age 紧跟 name，索引里有顺序 → 不排序
EXPLAIN SELECT name, age FROM tb_user WHERE name = '张三' ORDER BY age;
-- Extra: Using index

-- ✗ name 之后 age 还在变，status 无序 → 额外排序
EXPLAIN SELECT name, age FROM tb_user WHERE name = '张三' ORDER BY status;
-- Extra: Using index; Using filesort

-- 放大对比：10 万行全表排序，肉眼能看出快慢
EXPLAIN SELECT * FROM tb_user ORDER BY status;   -- filesort
EXPLAIN SELECT * FROM tb_user ORDER BY id;       -- 顺主键

-- 想看实际耗时（8.0.18+）：
-- EXPLAIN ANALYZE SELECT name, age FROM tb_user WHERE name = '张三' ORDER BY status;


/* =====================================================================
   04 GROUP BY 优化：只看 Extra 有没有 Using temporary
   ===================================================================== */

-- 建索引前（此时 status 上没有索引）
EXPLAIN SELECT status, COUNT(*) FROM tb_user GROUP BY status;
-- Extra: Using temporary; Using filesort

-- 给分组列建索引
CREATE INDEX idx_status ON tb_user(status);

-- 建索引后：临时表应该消失
EXPLAIN SELECT status, COUNT(*) FROM tb_user GROUP BY status;
-- Extra: 不再有 Using temporary

-- 如果两次结果一样，先查一下索引是不是早就存在了：
-- SHOW INDEX FROM tb_user;


/* =====================================================================
   05 LIMIT 优化：深分页
   ===================================================================== */

-- ✗ 扫 100010 行只返回 10 行
EXPLAIN SELECT * FROM tb_user LIMIT 100000, 10;

-- ✓ 延迟关联：先按覆盖索引取出 10 个主键，再回表
EXPLAIN SELECT t.* FROM tb_user t
JOIN (SELECT id FROM tb_user ORDER BY id LIMIT 100000, 10) x ON t.id = x.id;

-- ✓ 游标分页：从上一页最后一个 id 之后取
EXPLAIN SELECT * FROM tb_user WHERE id > 100000 ORDER BY id LIMIT 10;
-- rows ≈ 10


/* =====================================================================
   06 COUNT 优化：四种写法
   ===================================================================== */

SELECT COUNT(*)    AS 星号     FROM tb_user;
SELECT COUNT(1)    AS 数字一   FROM tb_user;
SELECT COUNT(id)   AS 主键列   FROM tb_user;
SELECT COUNT(name) AS 普通字段 FROM tb_user;
-- 结论：COUNT(*) 最快；COUNT(字段) 要逐行判断 NULL，最慢

-- 想量耗时：
-- SET profiling = 1;  依次执行上面四条；SHOW PROFILES;


/* =====================================================================
   07 UPDATE 优化：WHERE 走不走索引
   ===================================================================== */

-- ✓ 走主键：只锁一行
EXPLAIN UPDATE tb_user SET status = '2' WHERE id = 1;

-- ✗ age 没有索引：全表扫，扫到的行都要加锁
EXPLAIN UPDATE tb_user SET status = '2' WHERE age = 20;

-- 现在 status 已经有索引了，也可以对比这条：
EXPLAIN UPDATE tb_user SET name = '某某' WHERE status = '1';
-- 虽然走了 idx_status，但命中的行很多，锁的范围依然很大


/* =====================================================================
   判读清单（7 节各看什么）
   ─────────────────────────────────────────────────────────────
   01 插入     批量 + 一个事务，别一条条提交
   02 主键     自增优于随机；主键越短，二级索引越小
   03 排序     Extra 里有没有 Using filesort
   04 分组     Extra 里有没有 Using temporary
   05 分页     rows 是不是 ≈ 偏移量 + 条数
   06 统计     用 COUNT(*)，别用 COUNT(字段)
   07 更新     type 走没走索引；命中的行多不多
   ===================================================================== */
