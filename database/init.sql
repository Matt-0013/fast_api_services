-- MySQL initialization script for microservices (compatible with MySQL 8.x)
CREATE DATABASE IF NOT EXISTS microservicesdb
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;
USE microservicesdb;

-- Users table
CREATE TABLE IF NOT EXISTS users (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    email VARCHAR(255) NOT NULL,
    username VARCHAR(100) NOT NULL,
    full_name VARCHAR(255) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_users_email (email),
    UNIQUE KEY uq_users_username (username)
) ENGINE=InnoDB;

-- Orders table
CREATE TABLE IF NOT EXISTS orders (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    product_name VARCHAR(255) NOT NULL,
    quantity INT NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    total_amount DECIMAL(10,2) AS (price * quantity) STORED,
    status ENUM('pending','processing','completed','cancelled') NOT NULL DEFAULT 'pending',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_orders_user_id (user_id),
    INDEX idx_orders_status (status),
    INDEX idx_orders_created_at (created_at),
    CONSTRAINT fk_orders_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- Seed sample users
INSERT IGNORE INTO users (email, username, full_name) VALUES
    ('john.doe@example.com', 'johndoe', 'John Doe'),
    ('jane.smith@example.com', 'janesmith', 'Jane Smith'),
    ('admin@example.com', 'admin', 'System Administrator');

-- Seed sample orders
INSERT INTO orders (user_id, product_name, quantity, price, status) VALUES
    (1, 'Laptop Computer', 1, 999.99, 'completed'),
    (1, 'Wireless Mouse', 2, 29.99, 'pending'),
    (2, 'Office Chair', 1, 299.99, 'processing'),
    (3, 'Monitor Stand', 1, 49.99, 'completed')
ON DUPLICATE KEY UPDATE id = id;
