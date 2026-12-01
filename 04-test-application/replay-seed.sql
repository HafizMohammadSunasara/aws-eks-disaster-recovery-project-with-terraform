-- Packaging addition reconstructed from the five archived rows, not the original SQL file.
-- Use only on a new disposable test database; abort if a customers table already exists.
BEGIN;
CREATE TABLE customers (id integer PRIMARY KEY, name text NOT NULL, city text NOT NULL, balance numeric(12,2) NOT NULL);
INSERT INTO customers VALUES
(1,'Customer-A','Ahmedabad',50000.00),
(2,'Customer-B','Mumbai',75000.00),
(3,'Customer-C','Delhi',90000.00),
(4,'Customer-D','London',120000.00),
(5,'Customer-E','New York',250000.00);
COMMIT;
