-- Database initialization script for microservices
-- This script sets up the initial database schema

-- Create database (if not exists)
SELECT 'CREATE DATABASE microservicesdb'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'microservicesdb');

-- Connect to the microservices database
\c microservicesdb;

-- Create users table (for user service integration if needed)
CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    email VARCHAR(255) UNIQUE NOT NULL,
    username VARCHAR(100) UNIQUE NOT NULL,
    full_name VARCHAR(255) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create orders table (used by order service)
CREATE TABLE IF NOT EXISTS orders (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL,
    product_name VARCHAR(255) NOT NULL,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    price DECIMAL(10,2) NOT NULL CHECK (price > 0),
    total_amount DECIMAL(10,2) NOT NULL,
    status VARCHAR(50) DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'completed', 'cancelled')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);
CREATE INDEX IF NOT EXISTS idx_users_username ON users(username);
CREATE INDEX IF NOT EXISTS idx_orders_user_id ON orders(user_id);
CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status);
CREATE INDEX IF NOT EXISTS idx_orders_created_at ON orders(created_at);

-- Create a trigger to update the updated_at column
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply the trigger to both tables
DROP TRIGGER IF EXISTS update_users_updated_at ON users;
CREATE TRIGGER update_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_orders_updated_at ON orders;
CREATE TRIGGER update_orders_updated_at
    BEFORE UPDATE ON orders
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Insert sample data for testing (optional)
INSERT INTO users (email, username, full_name) VALUES
    ('john.doe@example.com', 'johndoe', 'John Doe'),
    ('jane.smith@example.com', 'janesmith', 'Jane Smith'),
    ('admin@example.com', 'admin', 'System Administrator')
ON CONFLICT (email) DO NOTHING;

INSERT INTO orders (user_id, product_name, quantity, price, total_amount, status) VALUES
    (1, 'Laptop Computer', 1, 999.99, 999.99, 'completed'),
    (1, 'Wireless Mouse', 2, 29.99, 59.98, 'pending'),
    (2, 'Office Chair', 1, 299.99, 299.99, 'processing'),
    (3, 'Monitor Stand', 1, 49.99, 49.99, 'completed')
ON CONFLICT DO NOTHING;