SET SERVEROUTPUT ON;
CREATE OR REPLACE PROCEDURE PROCESAR_GASTOS_COMUNES_DEUDORES (
    p_periodo VARCHAR2,
    p_valor_uf NUMBER
) AS
    v_periodo_anterior VARCHAR2(6);
    v_periodo_2anterior VARCHAR2(6);
    v_multa_uf NUMBER := 0;
    v_cant_periodos_deuda NUMBER := 0;
    v_tiene_pago NUMBER := 0;
    v_observacion VARCHAR2(80);
BEGIN
    -- TRUNCATE TABLE al inicio 
    EXECUTE IMMEDIATE 'TRUNCATE TABLE GASTO_COMUN_PAGO_CERO';
    
    DBMS_OUTPUT.PUT_LINE('Tabla GASTO_COMUN_PAGO_CERO truncada');

    v_periodo_anterior := TO_CHAR(ADD_MONTHS(TO_DATE(p_periodo,'YYYYMM'), -1),'YYYYMM');
    v_periodo_2anterior := TO_CHAR(ADD_MONTHS(TO_DATE(p_periodo,'YYYYMM'), -2),'YYYYMM');

    DBMS_OUTPUT.PUT_LINE('Procesando: ' || p_periodo);

    -- Cursor UNICO por edificio/depto (DISTINCT)
    FOR rec IN (
        SELECT DISTINCT gc.id_edif, gc.nro_depto, gc.numrun_rpgc
        FROM GASTO_COMUN gc 
        WHERE gc.anno_mes_pcgc IN (v_periodo_anterior, v_periodo_2anterior)
    ) LOOP
        
        -- Verificar si tiene ALGÚN pago en los 2 períodos
        SELECT COUNT(*) INTO v_tiene_pago
        FROM PAGO_GASTO_COMUN pg
        WHERE pg.id_edif = rec.id_edif 
        AND pg.nro_depto = rec.nro_depto
        AND pg.anno_mes_pcgc IN (v_periodo_anterior, v_periodo_2anterior);

        -- Si NO pagó NINGÚN período = DEUDOR
        IF v_tiene_pago = 0 THEN
            
            -- Contar períodos SIN pago
            SELECT COUNT(*) INTO v_cant_periodos_deuda
            FROM GASTO_COMUN gc2
            WHERE gc2.id_edif = rec.id_edif 
            AND gc2.nro_depto = rec.nro_depto 
            AND gc2.anno_mes_pcgc IN (v_periodo_anterior, v_periodo_2anterior);

            -- Multa según períodos adeudados
            IF v_cant_periodos_deuda = 1 THEN
                v_multa_uf := 2;
                v_observacion := 'Aviso de corte de combustible y agua';
            ELSIF v_cant_periodos_deuda >= 2 THEN
                v_multa_uf := 4;
                v_observacion := 'Corte servicios el 31/05/2026';
            END IF;

            -- INSERTAR UNA SOLA VEZ por depto
            INSERT INTO GASTO_COMUN_PAGO_CERO VALUES (
                p_periodo,
                rec.id_edif,
                (SELECT nombre_edif FROM EDIFICIO WHERE id_edif = rec.id_edif),
                '21886542-9',
                'Juan Jorge Pérez Gómez',
                rec.nro_depto,
                rec.numrun_rpgc || '-0',
                'ALICIA LORENA OPAZO RIQUELME',
                ROUND(v_multa_uf * p_valor_uf, 0),
                v_observacion
            );

            -- Actualizar multa
            UPDATE GASTO_COMUN 
            SET multa_gc = ROUND(v_multa_uf * p_valor_uf, 0)
            WHERE anno_mes_pcgc = p_periodo
            AND id_edif = rec.id_edif
            AND nro_depto = rec.nro_depto;

            DBMS_OUTPUT.PUT_LINE('DEUDOR: ' || rec.id_edif || '-' || rec.nro_depto || 
                               ' (' || v_cant_periodos_deuda || ' períodos)');
        END IF;
    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('TERMINADO ');
END;
/
EXEC PROCESAR_GASTOS_COMUNES_DEUDORES('202605', 29509);