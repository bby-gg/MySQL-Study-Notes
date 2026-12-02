USE study;

/* =====================================================================
   01 - SQL 优化测试（基础版）
   自包含：建表 → 造 10 万行 → 排序 / 分组 / 分页 / 统计 / 更新的对比

   ⚠️ 会 DROP TABLE tb_user 重建，和 02-索引 里 04 的那张同名表结构一样，
      但不能同时跑，各自独立执行即可。
   ===================================================================== */

-- 1. 建表
DROP TABLE IF EXISTS tb_user;

CREATE TABLE tb_user (
    id      INT AUTO_INCREMENT PRIMARY KEY,
    name    VARCHAR(50) NOT NULL,
    age     INT NOT NULL,
    status  VARCHAR(10) NOT NULL,
    phone   VARCHAR(11)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;

-- 2. 造 10 万行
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


/* ---------------------------------------------------------------------
   一、排序：有没有 Using filesort
   --------------------------------------------------------------------- */

-- ✓ 排序接在等值列后面：name 等值后 age 天然有序
EXPLAIN SELECT name, age FROM tb_user WHERE name = '张三' ORDER BY age;

-- ✗ name 之后 age 还在变，status 无序 → Using filesort
EXPLAIN SELECT name, age FROM tb_user WHERE name = '张三' ORDER BY status;


/* ---------------------------------------------------------------------
   二、分组：有没有 Using temporary
   --------------------------------------------------------------------- */

EXPLAIN SELECT status, COUNT(*) FROM tb_user GROUP BY status;
-- 没给 status 单独建索引时，通常会出现 Using temporary

CREATE INDEX idx_status ON tb_user(status);
EXPLAIN SELECT status, COUNT(*) FROM tb_user GROUP BY status;
-- 建完再看一次，对比 Extra 的变化


/* ---------------------------------------------------------------------
   三、分页：深分页 vs 先查主键
   --------------------------------------------------------------------- */

-- ✗ 扫 100010 行只返回 10 行
EXPLAIN SELECT * FROM tb_user LIMIT 100000, 10;
-- 看 rows ≈ 100010

-- ✓ 先用覆盖索引定位 10 个主键，再回表
EXPLAIN SELECT t.* FROM tb_user t
JOIN (SELECT id FROM tb_user ORDER BY id LIMIT 100000, 10) x ON t.id = x.id;

-- ✓ 游标分页：记住上一页最后一个 id
EXPLAIN SELECT * FROM tb_user WHERE id > 100000 ORDER BY id LIMIT 10;
-- rows ≈ 10


/* ---------------------------------------------------------------------
   四、统计：COUNT 的几种写法
   --------------------------------------------------------------------- */

-- 实际耗时用 SHOW PROFILES 或客户端计时看，这里只列出写法差异
SELECT COUNT(*)   AS 星号 FROM tb_user;
SELECT COUNT(1)   AS 数字一 FROM tb_user;
SELECT COUNT(id)  AS 主键 FROM tb_user;
SELECT COUNT(name) AS 普通字段 FROM tb_user;


/* ---------------------------------------------------------------------
   五、更新：WHERE 走不走索引
   --------------------------------------------------------------------- */

-- ✓ 走主键：只锁一行
EXPLAIN UPDATE tb_user SET status = '2' WHERE id = 1;

-- ✗ age 无索引：扫全表、锁很多行
EXPLAIN UPDATE tb_user SET status = '2' WHERE age = 20;


/* ---------------------------------------------------------------------
   判读清单
   ─────────────────────────────────────────────────────────────
   排序     Extra 里有 Using filesort 吗？
   分组     Extra 里有 Using temporary 吗？
   分页     rows 是不是 ≈ 偏移量 + 条数？
   统计     用 COUNT(*)，别用 COUNT(字段)
   更新     type 是不是走索引？不是的话锁的范围会很大
   ===================================================================== */
