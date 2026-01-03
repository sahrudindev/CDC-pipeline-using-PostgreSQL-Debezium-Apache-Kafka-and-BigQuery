"""
============================================================================
Mock Transactions Generator for CDC Pipeline
============================================================================
This script simulates a live e-commerce application by generating
random INSERT, UPDATE, and DELETE operations on the ecom_orders table.

Operations Distribution:
- INSERT: 70% probability (new orders)
- UPDATE: 20% probability (status changes)
- DELETE: 10% probability (order cancellations/removals)

Usage:
    python mock_transactions.py

Environment Variables (optional):
    DB_HOST: PostgreSQL host (default: localhost)
    DB_PORT: PostgreSQL port (default: 5432)
    DB_NAME: Database name (default: source_db)
    DB_USER: Database user (default: postgres)
    DB_PASSWORD: Database password (default: postgres)
============================================================================
"""

import os
import sys
import time
import random
import logging
from datetime import datetime
from typing import Optional

import psycopg2
from psycopg2 import sql, OperationalError
from faker import Faker

# ============================================================================
# Configuration
# ============================================================================

# Database connection settings (with environment variable overrides)
DB_CONFIG = {
    "host": os.getenv("DB_HOST", "localhost"),
    "port": os.getenv("DB_PORT", "5432"),
    "dbname": os.getenv("DB_NAME", "source_db"),
    "user": os.getenv("DB_USER", "postgres"),
    "password": os.getenv("DB_PASSWORD", "postgres"),
}

# Transaction simulation settings
OPERATION_WEIGHTS = {
    "INSERT": 70,
    "UPDATE": 20,
    "DELETE": 10,
}

# Order status options
ORDER_STATUSES = ["PENDING", "SHIPPED", "CANCELLED"]

# Time between operations (in seconds)
MIN_DELAY = 1.0
MAX_DELAY = 3.0

# ============================================================================
# Logging Setup
# ============================================================================

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s | %(levelname)-7s | %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger(__name__)

# ============================================================================
# Faker Instance
# ============================================================================

fake = Faker()

# ============================================================================
# Database Functions
# ============================================================================


def get_connection():
    """Establish a connection to PostgreSQL."""
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        conn.autocommit = True
        return conn
    except OperationalError as e:
        logger.error(f"❌ Failed to connect to database: {e}")
        raise


def wait_for_database(max_retries: int = 30, delay: int = 2) -> bool:
    """Wait for the database to be ready."""
    logger.info("⏳ Waiting for PostgreSQL to be ready...")
    
    for attempt in range(1, max_retries + 1):
        try:
            conn = psycopg2.connect(**DB_CONFIG)
            conn.close()
            logger.info("✅ PostgreSQL is ready!")
            return True
        except OperationalError:
            logger.warning(f"   Attempt {attempt}/{max_retries} - Database not ready, retrying in {delay}s...")
            time.sleep(delay)
    
    logger.error("❌ Could not connect to PostgreSQL after maximum retries.")
    return False


def setup_table(conn) -> None:
    """Create the ecom_orders table if it doesn't exist."""
    create_table_sql = """
    CREATE TABLE IF NOT EXISTS ecom_orders (
        order_id     SERIAL PRIMARY KEY,
        customer_name VARCHAR(100) NOT NULL,
        amount       DECIMAL(10, 2) NOT NULL,
        status       VARCHAR(20) NOT NULL DEFAULT 'PENDING',
        created_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
    """
    
    # Create an index on status for faster updates
    create_index_sql = """
    CREATE INDEX IF NOT EXISTS idx_ecom_orders_status 
    ON ecom_orders(status);
    """
    
    with conn.cursor() as cur:
        cur.execute(create_table_sql)
        cur.execute(create_index_sql)
    
    logger.info("✅ Table 'ecom_orders' is ready.")


def get_random_order_id(conn) -> Optional[int]:
    """Get a random existing order ID from the table."""
    with conn.cursor() as cur:
        cur.execute("SELECT order_id FROM ecom_orders ORDER BY RANDOM() LIMIT 1;")
        result = cur.fetchone()
        return result[0] if result else None


def get_order_count(conn) -> int:
    """Get the total number of orders in the table."""
    with conn.cursor() as cur:
        cur.execute("SELECT COUNT(*) FROM ecom_orders;")
        return cur.fetchone()[0]


# ============================================================================
# Transaction Operations
# ============================================================================


def insert_order(conn) -> None:
    """Insert a new random order into the database."""
    customer_name = fake.name()
    amount = round(random.uniform(10.00, 500.00), 2)
    status = "PENDING"  # New orders always start as PENDING
    
    insert_sql = """
    INSERT INTO ecom_orders (customer_name, amount, status, created_at, updated_at)
    VALUES (%s, %s, %s, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
    RETURNING order_id;
    """
    
    with conn.cursor() as cur:
        cur.execute(insert_sql, (customer_name, amount, status))
        order_id = cur.fetchone()[0]
    
    logger.info(
        f"🆕 INSERT | Order #{order_id} | "
        f"Customer: {customer_name} | "
        f"Amount: ${amount:.2f} | "
        f"Status: {status}"
    )


def update_order(conn) -> None:
    """Update the status of a random existing order."""
    order_id = get_random_order_id(conn)
    
    if order_id is None:
        logger.warning("⚠️  UPDATE skipped - No orders exist yet.")
        return
    
    # Get current status
    with conn.cursor() as cur:
        cur.execute("SELECT status FROM ecom_orders WHERE order_id = %s;", (order_id,))
        current_status = cur.fetchone()[0]
    
    # Determine new status (different from current)
    available_statuses = [s for s in ORDER_STATUSES if s != current_status]
    new_status = random.choice(available_statuses)
    
    update_sql = """
    UPDATE ecom_orders 
    SET status = %s, updated_at = CURRENT_TIMESTAMP 
    WHERE order_id = %s;
    """
    
    with conn.cursor() as cur:
        cur.execute(update_sql, (new_status, order_id))
    
    logger.info(
        f"✏️  UPDATE | Order #{order_id} | "
        f"Status: {current_status} → {new_status}"
    )


def delete_order(conn) -> None:
    """Delete a random existing order."""
    order_id = get_random_order_id(conn)
    
    if order_id is None:
        logger.warning("⚠️  DELETE skipped - No orders exist yet.")
        return
    
    # Get order details before deletion for logging
    with conn.cursor() as cur:
        cur.execute(
            "SELECT customer_name, amount, status FROM ecom_orders WHERE order_id = %s;",
            (order_id,)
        )
        customer_name, amount, status = cur.fetchone()
    
    delete_sql = "DELETE FROM ecom_orders WHERE order_id = %s;"
    
    with conn.cursor() as cur:
        cur.execute(delete_sql, (order_id,))
    
    logger.info(
        f"🗑️  DELETE | Order #{order_id} | "
        f"Customer: {customer_name} | "
        f"Amount: ${amount:.2f} | "
        f"Status: {status}"
    )


# ============================================================================
# Operation Selector
# ============================================================================


def select_operation() -> str:
    """Randomly select an operation based on configured weights."""
    operations = list(OPERATION_WEIGHTS.keys())
    weights = list(OPERATION_WEIGHTS.values())
    return random.choices(operations, weights=weights, k=1)[0]


def execute_operation(conn, operation: str) -> None:
    """Execute the specified operation."""
    if operation == "INSERT":
        insert_order(conn)
    elif operation == "UPDATE":
        update_order(conn)
    elif operation == "DELETE":
        delete_order(conn)


# ============================================================================
# Main Loop
# ============================================================================


def main():
    """Main entry point for the transaction simulator."""
    logger.info("=" * 60)
    logger.info("🚀 Starting Mock Transaction Generator")
    logger.info("=" * 60)
    logger.info(f"   Database: {DB_CONFIG['host']}:{DB_CONFIG['port']}/{DB_CONFIG['dbname']}")
    logger.info(f"   Operations: INSERT={OPERATION_WEIGHTS['INSERT']}%, "
                f"UPDATE={OPERATION_WEIGHTS['UPDATE']}%, "
                f"DELETE={OPERATION_WEIGHTS['DELETE']}%")
    logger.info("=" * 60)
    
    # Wait for database to be ready
    if not wait_for_database():
        sys.exit(1)
    
    # Establish connection
    conn = get_connection()
    
    # Setup table
    setup_table(conn)
    
    # Show initial state
    initial_count = get_order_count(conn)
    logger.info(f"📊 Initial order count: {initial_count}")
    logger.info("-" * 60)
    
    # Main transaction loop
    try:
        operation_count = 0
        while True:
            operation_count += 1
            operation = select_operation()
            
            try:
                execute_operation(conn, operation)
            except Exception as e:
                logger.error(f"❌ Error executing {operation}: {e}")
                # Reconnect if connection is lost
                try:
                    conn.close()
                except:
                    pass
                conn = get_connection()
            
            # Random delay between operations
            delay = random.uniform(MIN_DELAY, MAX_DELAY)
            time.sleep(delay)
            
            # Periodic status update
            if operation_count % 10 == 0:
                current_count = get_order_count(conn)
                logger.info(f"📊 Status: {operation_count} operations | {current_count} orders in table")
    
    except KeyboardInterrupt:
        logger.info("\n" + "=" * 60)
        logger.info("⛔ Shutting down gracefully...")
        final_count = get_order_count(conn)
        logger.info(f"📊 Final order count: {final_count}")
        logger.info(f"📊 Total operations performed: {operation_count}")
        logger.info("=" * 60)
    finally:
        conn.close()
        logger.info("👋 Connection closed. Goodbye!")


if __name__ == "__main__":
    main()
