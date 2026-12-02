


USE study;

-- 1. 建一张专门用来测性能的表
CREATE TABLE tb_user (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(50) NOT NULL,
    age INT NOT NULL,
    phone VARCHAR(11),
    profession VARCHAR(50)
);

-- 2. 快速造 10 万条数据（你多执行几次这段 INSERT，数据量就会翻倍）
INSERT INTO tb_user (name, age, phone, profession) 
VALUES ('张三', 20, '13800000001', '程序员');

INSERT INTO tb_user (name, age, phone, profession)
SELECT name, age, phone, profession FROM tb_user; 

-- 3. 测试无索引情况（看看 type 是不是 ALL）
EXPLAIN SELECT * FROM tb_user WHERE name = '张三';

-- 4. 给 name 字段加索引
CREATE INDEX idx_user_name ON tb_user(name);

-- 5. 再次测试有索引情况（看看 type 是不是 ref，key 是不是 idx_user_name）
EXPLAIN SELECT * FROM tb_user WHERE name = '张三';