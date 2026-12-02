-- 1. 创建普通索引（给 username 字段）
CREATE INDEX idx_username ON users(username);

-- 2. 创建唯一索引（假设我们要加一个 email 字段）
ALTER TABLE users ADD COLUMN email VARCHAR(100);CREATE UNIQUE INDEX idx_email ON users(email);

-- 3. 创建联合索引（给 username 和 created_at 一起建）
CREATE INDEX idx_username_time ON users(username, created_at);

-- 4. 建表时直接指定索引（另一种写法）
CREATE TABLE orders ( id INT PRIMARY KEY AUTO_INCREMENT, order_no VARCHAR(50), INDEX idx_order_no(order_no) -- 建表同时建索引);