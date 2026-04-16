-- 1. LIMPIEZA DE ENTORNO
DROP VIEW IF EXISTS v_reporte_detallado CASCADE;
DROP MATERIALIZED VIEW IF EXISTS mvw_resumen_ventas_sucursal CASCADE;
DROP TABLE IF EXISTS detalle_ventas CASCADE;
DROP TABLE IF EXISTS ventas CASCADE;
DROP TABLE IF EXISTS productos CASCADE;
DROP TABLE IF EXISTS clientes CASCADE;
DROP TABLE IF EXISTS sucursales CASCADE;
DROP TABLE IF EXISTS vendedores CASCADE;

-- 2. ESTRUCTURA DE TABLAS (Normalización Completa)
CREATE TABLE clientes (
    id_cliente SERIAL PRIMARY KEY,
    dni TEXT UNIQUE NOT NULL,
    nombre TEXT NOT NULL,
    direccion TEXT
);

CREATE TABLE sucursales (
    id_sucursal SERIAL PRIMARY KEY,
    nombre TEXT NOT NULL,
    ciudad TEXT NOT NULL
);

CREATE TABLE vendedores (
    id_vendedor SERIAL PRIMARY KEY,
    nombre TEXT NOT NULL,
    id_sucursal INT REFERENCES sucursales(id_sucursal)
);

CREATE TABLE productos (
    id_producto SERIAL PRIMARY KEY,
    producto_nombre TEXT NOT NULL,
    precio DECIMAL(10,2) NOT NULL,
    stock INT DEFAULT 0
);

CREATE TABLE ventas (
    id_venta SERIAL PRIMARY KEY,
    fecha DATE DEFAULT CURRENT_DATE,
    id_cliente INT REFERENCES clientes(id_cliente),
    id_sucursal INT REFERENCES sucursales(id_sucursal),
    id_vendedor INT REFERENCES vendedores(id_vendedor)
);

CREATE TABLE detalle_ventas (
    id_detalle SERIAL PRIMARY KEY,
    id_venta INT REFERENCES ventas(id_venta),
    id_producto INT REFERENCES productos(id_producto),
    cantidad INT NOT NULL CHECK (cantidad > 0)
);

-- 3. AUTOMATIZACIÓN (Trigger de Stock)
CREATE OR REPLACE FUNCTION fn_actualizar_stock()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE productos 
    SET stock = stock - NEW.cantidad
    WHERE id_producto = NEW.id_producto;

    IF (SELECT stock FROM productos WHERE id_producto = NEW.id_producto) < 0 THEN
        RAISE EXCEPTION 'Error: Stock insuficiente para el producto ID %', NEW.id_producto;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_descontar_stock
AFTER INSERT ON detalle_ventas
FOR EACH ROW EXECUTE FUNCTION fn_actualizar_stock();

-- 4. CARGA DE DATOS INICIALES
INSERT INTO clientes (dni, nombre, direccion) VALUES 
('12345', 'Juan Perez', 'Calle Nueva 999'),
('67890', 'Ana Lopez', 'Av. Bush 456'),
('11223', 'Ricardo Sosa', 'Calle Aroma 78');

INSERT INTO sucursales (nombre, ciudad) VALUES 
('Sucursal Norte', 'Santa Cruz'),
('Sucursal Sur', 'La Paz');

INSERT INTO vendedores (nombre, id_sucursal) VALUES 
('Carlos Gomez', 1),
('Maria Rojas', 2);

INSERT INTO productos (producto_nombre, precio, stock) VALUES 
('Vino Tinto', 50.00, 100),
('Detergente', 25.00, 50),
('Leche', 10.00, 20),
('Pan', 0.50, 500);

-- 5. REGISTRO DE VENTAS (Esto disparará los triggers automáticamente)
INSERT INTO ventas (fecha, id_cliente, id_sucursal, id_vendedor) VALUES 
('2023-10-01', 1, 1, 1),
('2023-10-02', 2, 2, 2);

INSERT INTO detalle_ventas (id_venta, id_producto, cantidad) VALUES 
(1, 1, 2), -- Vende 2 vinos (Stock de 100 a 98)
(1, 3, 5), -- Vende 5 leches (Stock de 20 a 15)
(2, 4, 50); -- Vende 50 panes (Stock de 500 a 450)

-- 6. OBJETOS DE CONSULTA
CREATE VIEW v_reporte_detallado AS
SELECT v.id_venta, v.fecha, c.nombre AS cliente, p.producto_nombre, dv.cantidad, (dv.cantidad * p.precio) AS subtotal
FROM ventas v
JOIN clientes c ON v.id_cliente = c.id_cliente
JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
JOIN productos p ON dv.id_producto = p.id_producto;

CREATE MATERIALIZED VIEW mvw_resumen_ventas_sucursal AS
SELECT s.nombre, SUM(dv.cantidad * p.precio) as total_recaudado
FROM sucursales s
JOIN ventas v ON s.id_sucursal = v.id_sucursal
JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
JOIN productos p ON dv.id_producto = p.id_producto
GROUP BY s.nombre;

PARTE 2: Implementación

1. Evolución del Modelo

La solución: Usar el tipo de dato JSONB.

Vamos a modificar nuestra tabla de productos (la que ya normalizaron) para que sea híbrida.

sql
-- Agregamos una columna de tipo JSONB para atributos variables
ALTER TABLE productos ADD COLUMN detalles_tecnicos JSONB;

-- Insertamos datos con estructuras distintas
UPDATE productos 
SET detalles_tecnicos = '{"bodega": "San Pedro", "año": 2021, "uva": "Malbec"}'
WHERE producto_nombre ILIKE '%Vino%';

UPDATE productos 
SET detalles_tecnicos = '{"fragancia": "Limon", "ph": 5.5, "biodegradable": true}'
WHERE producto_nombre ILIKE '%Detergente%';

2. Consultas tipo NoSQL

Los operadores clave de Postgres para JSONB:

->> : Obtiene el valor como texto.
@> : Verifica si el JSON contiene cierta llave/valor (operador de contención).

sql
-- Buscar todos los productos que sean "Malbec"
SELECT producto_nombre, detalles_tecnicos->>'uva' as cepa
FROM productos
WHERE detalles_tecnicos @> '{"uva": "Malbec"}';