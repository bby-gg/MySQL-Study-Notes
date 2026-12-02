USE study;

/* =====================================================================
   04 - 索引失效测试（基础版）
   只保留 6 个最常见的失效场景，配合课程进度够用了。
   （!=、IS NULL、字符集转换、深度分页这些进阶内容暂时不放进来）

   ⚠️ 与 03-EXPLAIN测试.sql 的 tb_user 结构不同（03 有 profession，
      本文件有 status），两个脚本不能顺序连跑，本文件开头会 DROP 重建。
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

-- 2. 造 10 万行数据
--    数据太少的话，优化器无论有没有索引都选全表扫描，测不出效果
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

SELECT COUNT(*) AS 数据量 FROM tb_user;   -- 必须 ≥ 10 万

-- 3. 建索引
--    联合索引列顺序：name, age, status —— 最左前缀的实验全靠它
CREATE INDEX idx_name_age_status ON tb_user(name, age, status);
CREATE INDEX idx_phone ON tb_user(phone);

SHOW INDEX FROM tb_user;

-- 4. 先确认有索引时是正常的（后面失效场景拿来对比）
EXPLAIN SELECT * FROM tb_user WHERE name = '张三';
-- 预期：type=ref，key=idx_name_age_status


/* ---------------------------------------------------------------------
   场景 1：最左前缀法则
   --------------------------------------------------------------------- */

-- ✗ 跳过最左列 name，直接用 age → 索引用不上
EXPLAIN SELECT * FROM tb_user WHERE age = 20;
-- 预期：type=ALL，possible_keys=NULL

-- ✗ name + status，中间跳过 age → 只能用到 name 这一列
EXPLAIN SELECT * FROM tb_user WHERE name = '张三' AND status = '1';
-- 预期：key=idx_name_age_status，但 key_len=202，只体现了 name 一列

-- ✗ 范围条件截断：age 用了 >，后面的 status 就用不上
EXPLAIN SELECT name, age, status FROM tb_user
WHERE name = '张三' AND age > 20 AND status = '1';
-- 预期：key_len=206，只到 name + age（202 + 4）


/* ---------------------------------------------------------------------
   场景 2：索引列上做运算
   --------------------------------------------------------------------- */

-- ✗ age + 1 = 21，索引里存的是 age 原值，没法定位
EXPLAIN SELECT * FROM tb_user WHERE age + 1 = 21;
-- 预期：type=ALL

-- ✓ 把运算挪到右边
EXPLAIN SELECT * FROM tb_user WHERE age = 21 - 1;


/* ---------------------------------------------------------------------
   场景 3：索引列上使用函数
   --------------------------------------------------------------------- */

-- ✗ 对 name 用了 SUBSTRING，每一行都要先算函数
EXPLAIN SELECT * FROM tb_user WHERE SUBSTRING(name, 1, 1) = '张';
-- 预期：type=ALL

-- ✓ 改成前缀匹配
EXPLAIN SELECT * FROM tb_user WHERE name LIKE '张%';
-- 预期：type=range


/* ---------------------------------------------------------------------
   场景 4：隐式类型转换（phone 是字符串类型）
   --------------------------------------------------------------------- */

-- ✗ 字符串列拿数字比，MySQL 会把列逐行转成数字，等于对列做了运算
EXPLAIN SELECT * FROM tb_user WHERE phone = 13800000001;
-- 预期：type=ALL（possible_keys 有 idx_phone，但 key=NULL）

-- ✓ 加引号，类型一致，正常走索引
EXPLAIN SELECT * FROM tb_user WHERE phone = '13800000001';
-- 预期：type=ref，key=idx_phone


/* ---------------------------------------------------------------------
   场景 5：LIKE 以 % 开头
   --------------------------------------------------------------------- */

-- ✗ 前导 % 找不到起点，只能一行行比
EXPLAIN SELECT * FROM tb_user WHERE name LIKE '%三';
-- 预期：type=ALL

-- ✓ 后置 % 是前缀匹配，走范围
EXPLAIN SELECT * FROM tb_user WHERE name LIKE '张%';
-- 预期：type=range


/* ---------------------------------------------------------------------
   场景 6：OR 连接的条件里有一边用不上索引
   --------------------------------------------------------------------- */

-- ✗ age 单独用不上联合索引，OR 要求两边都能定位，结果整体退化
EXPLAIN SELECT * FROM tb_user WHERE name = '张三' OR age = 20;
-- 预期：type=ALL


/* ---------------------------------------------------------------------
   小结：记 6 句话就够
   ─────────────────────────────────────────────────────────────
   1. 最左前缀     跳过最左列 / 中间断列 / 范围之后的列 → 用不上
   2. 列上做运算   age + 1 = 21 这种 → 失效（挪到右边就好）
   3. 列上用函数   SUBSTRING(name,1,1) 这种 → 失效（改 LIKE '张%'）
   4. 隐式转换     字符串列写成了数字 → 失效（加引号）
   5. 前导 %       LIKE '%三' → 失效（只能 LIKE '张%'）
   6. OR           有一边没索引 → 整体失效
   ─────────────────────────────────────────────────────────────
   判断依据就看三列：type 是不是 ALL、key 是不是空、
   possible_keys 有值但 key 是空（说明有索引但没用上）。
   ===================================================================== */
