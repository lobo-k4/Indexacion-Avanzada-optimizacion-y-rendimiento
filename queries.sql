--PARTE 3: El Reto NoSQL 
--1. Modificar tabla ventas (agregar JSONB)
ALTER TABLE ventas 
ADD COLUMN metadatos JSONB;
--2. Insertar registros con diferentes estructuras JSON
UPDATE ventas 
SET metadatos = '{"gps": "17.3935,-66.1570", "dispositivo": "Samsung A52"}'
WHERE id_venta = 1;

UPDATE ventas 
SET metadatos = '{"dispositivo": "iPhone 13", "nota": "Cliente frecuente"}'
WHERE id_venta = 2;

-- Insertamos una nueva venta con otro tipo de metadata
INSERT INTO ventas (fecha, id_cliente, id_sucursal, id_vendedor, metadatos)
VALUES ('2023-10-03', 3, 1, 1, '{"gps": "17.4000,-66.1500", "audio": "nota_voz_001.wav"}');
--3. Consulta de poder 🔍

-- Mostrar solo ventas que tengan GPS:

SELECT 
    id_venta,
    metadatos->>'gps' AS ubicacion
FROM ventas
WHERE metadatos ? 'gps';

-- Mostrar ventas que tengan dispositivo:

SELECT 
    id_venta,
    metadatos->>'dispositivo' AS dispositivo
FROM ventas
WHERE metadatos ? 'dispositivo';

-- Explicación corta (por si te preguntan en clase):

--->> extrae el valor como texto
--? verifica si existe la clave
--JSONB permite guardar datos distintos sin cambiar la estructura de la tabla
-- 🔹 EXAMEN: "La Gran Migración Inversa"
--1. Crear tabla documental (JSONB)
CREATE TABLE reporte_documental (
    id_reporte SERIAL PRIMARY KEY,
    data JSONB
);
--2. Volcar datos de la vista materializada a JSON
INSERT INTO reporte_documental (data)
SELECT jsonb_build_object(
    'sucursal', nombre,
    'total_recaudado', total_recaudado
)
FROM mvw_resumen_ventas_sucursal;
--3. Consulta del total desde JSON 🔥

-- Ver todo el contenido:

SELECT * FROM reporte_documental;

-- Obtener solo el total recaudado:

SELECT 
    id_reporte,
    data->>'total_recaudado' AS total
FROM reporte_documental;

-- Filtrar sucursal específica:

SELECT 
    data->>'sucursal' AS sucursal,
    data->>'total_recaudado' AS total
FROM reporte_documental
WHERE data->>'sucursal' = 'Sucursal Norte';


-----------------------------------------------
-----------------------------------------------

--1. Modificar la tabla para agregar relación
ALTER TABLE reporte_documental
ADD COLUMN id_sucursal INT;

ALTER TABLE reporte_documental
ADD CONSTRAINT fk_reporte_sucursal
FOREIGN KEY (id_sucursal)
REFERENCES sucursales(id_sucursal);
-- 2. Insertar datos correctamente enlazados

--Ahora NO solo guardamos JSON, también la relación:

INSERT INTO reporte_documental (id_sucursal, data)
SELECT 
    s.id_sucursal,
    jsonb_build_object(
        'sucursal', s.nombre,
        'total_recaudado', SUM(dv.cantidad * p.precio)
    )
FROM sucursales s
JOIN ventas v ON s.id_sucursal = v.id_sucursal
JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
JOIN productos p ON dv.id_producto = p.id_producto
GROUP BY s.id_sucursal, s.nombre;
-- 3. Consulta combinando JSON + Relación
SELECT 
    r.id_reporte,
    s.nombre AS sucursal,
    r.data->>'total_recaudado' AS total
FROM reporte_documental r
JOIN sucursales s ON r.id_sucursal = s.id_sucursal;


---------------------------------------------------------------------

-----------------------------------------------
---Optimización y Rendimiento en PostgreSQL 
-----------------------------------------------

--DIAGNÓSTICO INICIAL
-- Ver cómo trabaja sin índice (LENTO)
EXPLAIN ANALYZE 
SELECT * FROM ventas WHERE fecha = '2023-10-01';

--CREAR ÍNDICE B-TREE
-- Índice para acelerar búsquedas por fecha
CREATE INDEX idx_ventas_fecha ON ventas(fecha); 

--VOLVER A MEDIR
EXPLAIN ANALYZE 
SELECT * FROM ventas WHERE fecha = '2023-10-01';

--PARTE B – JSONB + GIN
--1. AGREGAR COLUMNA JSONB
ALTER TABLE productos ADD COLUMN detalles_tecnicos JSONB;

--2. INSERTAR DATOS
UPDATE productos 
SET detalles_tecnicos = '{"bodega": "San Pedro", "uva": "Malbec"}' 
WHERE producto_nombre = 'Vino Tinto';

UPDATE productos 
SET detalles_tecnicos = '{"marca": "Pil", "litros": 1, "tipo": "Entera"}' 
WHERE producto_nombre = 'Leche';

--3. CONSULTA SIN ÍNDICE
EXPLAIN ANALYZE
SELECT * FROM productos 
WHERE detalles_tecnicos @> '{"uva": "Malbec"}';
--4. CREAR ÍNDICE GIN
CREATE INDEX idx_productos_detalles_gin 
ON productos USING GIN (detalles_tecnicos);

--VOLVER A MEDIR
EXPLAIN ANALYZE
SELECT * FROM productos 
WHERE detalles_tecnicos @> '{"uva": "Malbec"}';

-----------------------------------------------
---RETO DE LA CLASE 
-----------------------------------------------
--1. ÍNDICE COMPUESTO
CREATE INDEX idx_cliente_fecha 
ON ventas(id_cliente, fecha);

--Optimiza búsquedas combinadas:
SELECT * FROM ventas 
WHERE id_cliente = 1 AND fecha = '2023-10-01';

--2. ÍNDICE EN VISTA MATERIALIZADA
CREATE INDEX idx_mvw_sucursal 
ON mvw_resumen_ventas_sucursal (nombre);

--PARA PROBAR EL RENDIMIENTO
EXPLAIN ANALYZE
SELECT * 
FROM mvw_resumen_ventas_sucursal
WHERE nombre = 'Sucursal Norte';