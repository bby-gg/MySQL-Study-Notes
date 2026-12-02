-- 1. 指定使用的数据库（如果我的库名就叫 study）
USE study;

-- 2. 创建 users 表
CREATE TABLE users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 3. 查看 users 表的索引（原代码中缺失了表名，这里已补全）
SHOW INDEX FROM users;