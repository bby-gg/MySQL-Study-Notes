USE study;

/* =====================================================================
   01 - 视图测试（基础版）
   对应 4 篇笔记：
     01 视图介绍与基本语法 / 02 检查选项 / 03 视图的更新及作用 / 04 视图案例

   自包含：建 dept、emp → 建各类视图 → 验证查询、更新、检查选项
   ===================================================================== */

-- 0. 准备数据
DROP VIEW IF EXISTS v_emp_dev, v_emp_public, v_emp_under30, v_emp_v2, v_emp_v3, v_dept_count;
DROP TABLE IF EXISTS emp;
DROP TABLE IF EXISTS dept;

CREATE TABLE dept (
    id   INT PRIMARY KEY,
    name VARCHAR(20) NOT NULL
);

CREATE TABLE emp (
    id      INT PRIMARY KEY,
    name    VARCHAR(20) NOT NULL,
    age     INT,
    gender  CHAR(1),
    dept_id INT,
    salary  DECIMAL(10, 2)
);

INSERT INTO dept VALUES (1, '研发部'), (2, '销售部'), (3, '财务部');
INSERT INTO emp VALUES
(1, '张三', 28, '男', 1, 12000.00),
(2, '李四', 31, '男', 2,  9000.00),
(3, '王五', 26, '女', 1, 11000.00),
(4, '赵六', 35, '男', 3, 15000.00);

SELECT * FROM emp;


/* =====================================================================
   01 视图介绍与基本语法
   ===================================================================== */

-- 创建视图：只暴露三个列（不含 salary）
CREATE VIEW v_emp_public AS
SELECT id, name, dept_id FROM emp;

SELECT * FROM v_emp_public;

-- 查看视图的定义（能看到那条 SELECT）
SHOW CREATE VIEW v_emp_public;

-- 修改视图：用 OR REPLACE 重建
CREATE OR REPLACE VIEW v_emp_public AS
SELECT id, name, dept_id, age FROM emp;

-- 删除视图
-- DROP VIEW v_emp_public;


/* =====================================================================
   02 检查选项：CASCADED / LOCAL
   ===================================================================== */

-- 不带检查选项：插入不满足条件的数据会被“悄悄收下”
CREATE VIEW v_emp_under30 AS
SELECT id, name, age FROM emp WHERE age < 30;

INSERT INTO v_emp_under30 (id, name, age) VALUES (10, '周九', 33);
-- 插入成功，但 emp 里多了一行 33 岁；再查 v_emp_under30 却看不到它
SELECT * FROM v_emp_under30;
SELECT * FROM emp WHERE id = 10;

-- 带检查选项：不满足条件的插入会被拒绝
CREATE OR REPLACE VIEW v_emp_under30 AS
SELECT id, name, age FROM emp WHERE age < 30
WITH CHECK OPTION;

INSERT INTO v_emp_under30 (id, name, age) VALUES (11, '吴十', 40);
-- 报错：CHECK OPTION 不通过（这条留着看报错，报完继续往下跑）

-- 视图套视图：CASCADED 检查所有层
CREATE VIEW v_emp_v2 AS
SELECT id, name, age FROM v_emp_under30 WHERE age > 20
WITH CASCADED CHECK OPTION;
-- 实际同时检查 age < 30 和 age > 20

INSERT INTO v_emp_v2 (id, name, age) VALUES (12, '郑十一', 35);
-- 报错：35 满足 age > 20，但不满足底层视图的 age < 30

-- 视图套视图：LOCAL 只检查本层 + 底层写了检查选项的层
CREATE VIEW v_emp_v3 AS
SELECT id, name, age FROM v_emp_under30 WHERE age > 20
WITH LOCAL CHECK OPTION;
-- v_emp_under30 写了 CHECK OPTION，所以这一层仍会被检查


/* =====================================================================
   03 视图的更新及作用
   ===================================================================== */

-- 可更新视图：一行对应基表一行
CREATE OR REPLACE VIEW v_emp_public AS
SELECT id, name, dept_id, age FROM emp;

UPDATE v_emp_public SET age = 27 WHERE id = 1;
SELECT * FROM emp WHERE id = 1;   -- 基表确实改了

-- 不可更新视图：带聚合，UPDATE 会报错
CREATE VIEW v_dept_count AS
SELECT dept_id, COUNT(*) AS 人数 FROM emp GROUP BY dept_id;

-- UPDATE v_dept_count SET 人数 = 5 WHERE dept_id = 1;
-- 报错：视图行与基表行不一一对应


/* =====================================================================
   04 视图案例：列权限 + 行权限
   ===================================================================== */

-- 列权限：普通员工视图，屏蔽 salary
CREATE OR REPLACE VIEW v_emp_public AS
SELECT id, name, dept_id FROM emp;

-- 行权限：研发部视图，只允许 dept_id = 1
CREATE VIEW v_emp_dev AS
SELECT id, name, dept_id FROM emp WHERE dept_id = 1
WITH CASCADED CHECK OPTION;

SELECT * FROM v_emp_dev;

-- ✓ 满足条件，允许写入
INSERT INTO v_emp_dev (id, name, dept_id) VALUES (8, '孙八', 1);

-- ✗ 不满足条件，被拒绝（这条留着看报错）
INSERT INTO v_emp_dev (id, name, dept_id) VALUES (9, '钱七', 2);

-- 通过视图更新基表
UPDATE v_emp_dev SET name = '张三三' WHERE id = 1;
SELECT * FROM emp WHERE id = 1;


/* =====================================================================
   判读清单
   ─────────────────────────────────────────────────────────────
   视图是什么     存的是 SELECT，不是数据；查视图 = 执行那条 SQL
   能更新吗       视图一行 = 基表一行才行；有 GROUP BY / DISTINCT / UNION 就不行
   检查选项       不加 → 越界数据能写进基表；CASCADED（默认）→ 检查所有层
                  LOCAL → 只检查本层 + 底层写了检查选项的层
   典型用途       屏蔽敏感列（权限）、限制数据范围、封装复杂查询
   ===================================================================== */
