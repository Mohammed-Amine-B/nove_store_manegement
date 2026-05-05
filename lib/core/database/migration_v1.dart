import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'database_migration.dart';

class MigrationV1 extends DatabaseMigration {
  const MigrationV1();

  @override
  int get version => 1;

  @override
  Future<void> apply(DatabaseExecutor db) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;

    await db.execute('''
      CREATE TABLE categories (
        category_id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE products (
        product_id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category_id INTEGER NOT NULL,
        barcode TEXT,
        purchase_price_minor INTEGER,
        selling_price_minor INTEGER NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 0,
        image_path TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        CHECK (purchase_price_minor IS NULL OR purchase_price_minor >= 0),
        CHECK (selling_price_minor >= 0),
        CHECK (quantity >= 0),
        CHECK (is_active IN (0, 1)),
        FOREIGN KEY (category_id)
          REFERENCES categories (category_id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE customers (
        customer_id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        note TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        CHECK (is_active IN (0, 1))
      )
    ''');

    await db.execute('''
      CREATE TABLE sales (
        sale_id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER,
        sold_at_ms INTEGER NOT NULL,
        total_amount_minor INTEGER NOT NULL,
        paid_amount_minor INTEGER NOT NULL DEFAULT 0,
        remaining_amount_minor INTEGER NOT NULL DEFAULT 0,
        payment_status TEXT NOT NULL DEFAULT 'paid',
        status TEXT NOT NULL DEFAULT 'active',
        cancel_reason TEXT,
        cancelled_at_ms INTEGER,
        created_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        CHECK (total_amount_minor >= 0),
        CHECK (paid_amount_minor >= 0),
        CHECK (remaining_amount_minor >= 0),
        CHECK (paid_amount_minor <= total_amount_minor),
        CHECK (paid_amount_minor + remaining_amount_minor = total_amount_minor),
        CHECK (payment_status IN ('paid', 'partial', 'unpaid')),
        CHECK (status IN ('active', 'cancelled')),
        FOREIGN KEY (customer_id)
          REFERENCES customers (customer_id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE sale_items (
        sale_item_id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name_snapshot TEXT NOT NULL,
        category_name_snapshot TEXT NOT NULL,
        quantity_sold INTEGER NOT NULL,
        unit_price_snapshot_minor INTEGER NOT NULL,
        purchase_price_snapshot_minor INTEGER,
        total_amount_minor INTEGER NOT NULL,
        CHECK (quantity_sold > 0),
        CHECK (unit_price_snapshot_minor >= 0),
        CHECK (
          purchase_price_snapshot_minor IS NULL OR
          purchase_price_snapshot_minor >= 0
        ),
        CHECK (total_amount_minor >= 0),
        FOREIGN KEY (sale_id)
          REFERENCES sales (sale_id)
          ON DELETE RESTRICT,
        FOREIGN KEY (product_id)
          REFERENCES products (product_id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE customer_payments (
        payment_id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        amount_minor INTEGER NOT NULL,
        paid_at_ms INTEGER NOT NULL,
        note TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        void_reason TEXT,
        voided_at_ms INTEGER,
        created_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        CHECK (amount_minor > 0),
        CHECK (status IN ('active', 'voided')),
        FOREIGN KEY (customer_id)
          REFERENCES customers (customer_id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        settings_id INTEGER PRIMARY KEY,
        shop_name TEXT,
        currency_symbol TEXT NOT NULL DEFAULT 'DA',
        pin_hash TEXT,
        default_low_stock_threshold INTEGER NOT NULL DEFAULT 5,
        created_at_ms INTEGER NOT NULL,
        updated_at_ms INTEGER NOT NULL,
        CHECK (settings_id = 1),
        CHECK (default_low_stock_threshold >= 0)
      )
    ''');

    await _createIndexes(db);

    await db.insert('settings', {
      'settings_id': 1,
      'currency_symbol': 'DA',
      'default_low_stock_threshold': 5,
      'created_at_ms': nowMs,
      'updated_at_ms': nowMs,
    });
  }

  Future<void> _createIndexes(DatabaseExecutor db) async {
    await db.execute(
      'CREATE UNIQUE INDEX idx_categories_name_unique '
      'ON categories (name COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX idx_products_barcode_unique '
      'ON products (barcode) WHERE barcode IS NOT NULL',
    );
    await db.execute('CREATE INDEX idx_products_name ON products (name)');
    await db.execute(
      'CREATE INDEX idx_products_name_nocase '
      'ON products (name COLLATE NOCASE)',
    );
    await db.execute(
      'CREATE INDEX idx_products_category_id ON products (category_id)',
    );
    await db.execute(
      'CREATE INDEX idx_products_is_active ON products (is_active)',
    );
    await db.execute(
      'CREATE INDEX idx_products_quantity ON products (quantity)',
    );
    await db.execute(
      'CREATE INDEX idx_products_selling_price '
      'ON products (selling_price_minor)',
    );
    await db.execute(
      'CREATE INDEX idx_products_purchase_price '
      'ON products (purchase_price_minor)',
    );
    await db.execute('CREATE INDEX idx_sales_sold_at ON sales (sold_at_ms)');
    await db.execute(
      'CREATE INDEX idx_sales_sold_at_status ON sales (sold_at_ms, status)',
    );
    await db.execute(
      'CREATE INDEX idx_sales_customer_id ON sales (customer_id)',
    );
    await db.execute(
      'CREATE INDEX idx_sales_customer_status ON sales (customer_id, status)',
    );
    await db.execute('CREATE INDEX idx_sales_status ON sales (status)');
    await db.execute(
      'CREATE INDEX idx_sale_items_sale_id ON sale_items (sale_id)',
    );
    await db.execute(
      'CREATE INDEX idx_sale_items_product_id ON sale_items (product_id)',
    );
    await db.execute('CREATE INDEX idx_customers_name ON customers (name)');
    await db.execute(
      'CREATE INDEX idx_customers_name_nocase '
      'ON customers (name COLLATE NOCASE)',
    );
    await db.execute('CREATE INDEX idx_customers_phone ON customers (phone)');
    await db.execute(
      'CREATE INDEX idx_customers_is_active ON customers (is_active)',
    );
    await db.execute(
      'CREATE INDEX idx_customer_payments_customer_id '
      'ON customer_payments (customer_id)',
    );
    await db.execute(
      'CREATE INDEX idx_customer_payments_customer_status '
      'ON customer_payments (customer_id, status)',
    );
    await db.execute(
      'CREATE INDEX idx_customer_payments_paid_at '
      'ON customer_payments (paid_at_ms)',
    );
  }
}
