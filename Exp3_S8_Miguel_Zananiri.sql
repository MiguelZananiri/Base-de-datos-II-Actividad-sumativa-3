--[CASO 1: Estrategia de seguridad]

--[Crear usuario 1]
CREATE USER PRY2205_USER1
IDENTIFIED BY "PASSWORD.User_1"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA UNLIMITED ON USERS;

GRANT CREATE SESSION TO PRY2205_USER1;

--[Crear usuario 2]
CREATE USER PRY2205_USER2
IDENTIFIED BY "PASSWORD.User_2"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA UNLIMITED ON USERS;

GRANT CREATE SESSION TO PRY2205_USER2;

-- Crear roles
CREATE ROLE PRY2205_ROL_D;
CREATE ROLE PRY2205_ROL_P;

-- Asignar privilegios a los roles
GRANT CREATE TABLE, CREATE VIEW, CREATE SYNONYM, CREATE PUBLIC SYNONYM, CREATE ANY INDEX TO PRY2205_ROL_D;
GRANT CREATE TABLE, CREATE SEQUENCE, CREATE TRIGGER TO PRY2205_ROL_P;

-- Asignar roles a los usuarios
GRANT PRY2205_ROL_D TO PRY2205_USER1;
GRANT PRY2205_ROL_D TO PRY2205_USER1;

-- Crear sinonimo publico
CREATE PUBLIC SYNONYM INFORME_STOCKS FOR PRY2205_USER2.CONTROL_STOCK_LIBROS;
CREATE PUBLIC SYNONYM DETALLE_MULTAS FOR PRY2205_USER1.VW_DETALLE_MULTAS;

--[CASO 2: Creacion de informe]
-- Crear secuencia
BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE SEQ_CONTROL_STOCK';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

CREATE SEQUENCE SEQ_CONTROL_STOCK
  START WITH 1
  INCREMENT BY 1
  NOCACHE
  NOCYCLE;

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE CONTROL_STOCK_LIBROS';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

--Crear tabla
CREATE TABLE CONTROL_STOCK_LIBROS AS
SELECT
    SEQ_CONTROL_STOCK.NEXTVAL AS id_control,
    l.libroid AS libro_id,
    l.nombre_libro AS nombre_id,
    
    NVL(ej.total_ejemplares, 0) AS total_ejemplares,
    NVL(pr.en_prestamo, 0) AS en_prestamo,
    
    NVL(ej.total_ejemplares, 0) - NVL(pr.en_prestamo, 0) AS disponibles,

    ROUND((NVL(pr.en_prestamo, 0) / ej.total_ejemplares) * 100, 2) AS porcentaje_prestamo,

    CASE
        WHEN NVL(ej.total_ejemplares, 0) - NVL(pr.en_prestamo, 0) > 2 THEN 'S'
        ELSE 'N'
    END AS stock_critico

FROM LIBRO l

-- Total ejemplares por libro
LEFT JOIN (
    SELECT libroid, COUNT(*) AS total_ejemplares
    FROM EJEMPLAR
    GROUP BY libroid
) ej ON ej.libroid = l.libroid

-- Ejemplares en préstamo
JOIN (
    SELECT libroid, COUNT(*) AS en_prestamo
    FROM PRESTAMO
    WHERE EXTRACT(YEAR FROM fecha_entrega) = EXTRACT(YEAR FROM SYSDATE) -2 
    AND empleadoid IN (190, 180, 150)
    GROUP BY libroid
) pr ON pr.libroid = l.libroid;

-- Consultar informe
SELECT * FROM INFORME_STOCKS
ORDER BY libro_id;

-- [CASO 3: Optimizacion de sentencias SQL]
BEGIN
    EXECUTE IMMEDIATE 'DROP VIEW VW_DETALLE_MULTAS';
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

CREATE VIEW VW_DETALLE_MULTAS AS
SELECT p.prestamoid AS id_prestamo,
INITCAP(a.nombre) || ' ' || INITCAP(a.apaterno) AS nombre_alumno,
c.descripcion AS nombre_carrera,
p.libroid AS id_libro,

TO_CHAR(l.precio, 'FM$999G999G999') AS valor_libro,
TO_CHAR(p.fecha_termino, 'DD/MM/YYYY') AS fecha_termino,
TO_CHAR(p.fecha_entrega, 'DD/MM/YYYY') AS fecha_entrega,

p.fecha_entrega - p.fecha_termino AS dias_atraso,

TO_CHAR((p.fecha_entrega - p.fecha_termino) * (l.precio * 0.03),'FM$999G999G999') AS valor_multa,
NVL(porc_rebaja_multa, 0) AS porcentaje_rebaja_multa,
TO_CHAR(NVL(p.fecha_entrega - p.fecha_termino, 0) * (l.precio * 0.03) * (1 - NVL(porc_rebaja_multa / 100, 0)), 'FM$999G999G999') AS valor_multa_rebajada

FROM ALUMNO a
JOIN PRESTAMO p ON p.alumnoid = a.alumnoid
JOIN CARRERA c ON c.carreraid = a.carreraid
JOIN LIBRO l ON l.libroid = p.libroid
LEFT JOIN REBAJA_MULTA r ON r.carreraid = a.carreraid
WHERE EXTRACT(YEAR FROM p.fecha_termino) = EXTRACT(YEAR FROM SYSDATE) - 2
AND fecha_termino < fecha_entrega
ORDER BY fecha_entrega DESC;

-- Crear indices
CREATE INDEX idx_alumno_carrera ON ALUMNO(carreraid);

CREATE INDEX idx_prestamo_alumno ON PRESTAMO(alumnoid);

CREATE INDEX idx_prestamo_libro ON PRESTAMO(libroid);

CREATE INDEX idx_pretamo_fechas ON PRESTAMO(fecha_termino, fecha_entrega);

-- Consultar informe
SELECT * FROM DETALLE_MULTAS;
