
-- Finalizacao controlada do ETL
-- Lote inicial da Biblioteca Pessoal
-- 150 registros elegiveis e 1 rejeitado
-- Operacao idempotente

BEGIN;

SET LOCAL lock_timeout = '10s';

LOCK TABLE
    public.livros,
    public.acervo,
    staging.mapeamento_livros
IN SHARE MODE;

LOCK TABLE staging.livros_importacao
IN SHARE ROW EXCLUSIVE MODE;

DO $$
DECLARE
    v_validados INTEGER;
    v_atualizados INTEGER;
BEGIN

    -- Validar os registros originais.

    IF (
        SELECT COUNT(*)
        FROM staging.livros_importacao
    ) <> 151 THEN
        RAISE EXCEPTION
            'Quantidade de registros staging incorreta';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM staging.livros_importacao
        WHERE status_importacao = 'REJEITADO'
    ) <> 1 THEN
        RAISE EXCEPTION
            'Quantidade de rejeitados incorreta';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM staging.livros_importacao
        WHERE status_importacao IN (
            'VALIDADO',
            'PROCESSADO'
        )
    ) <> 150 THEN
        RAISE EXCEPTION
            'Quantidade de registros elegiveis incorreta';
    END IF;

    -- Validar as tabelas de destino.

    IF (
        SELECT COUNT(*)
        FROM public.livros
    ) <> 150 THEN
        RAISE EXCEPTION
            'Quantidade de livros incorreta';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.acervo
    ) <> 150 THEN
        RAISE EXCEPTION
            'Quantidade de registros do acervo incorreta';
    END IF;

    IF (
        SELECT COUNT(DISTINCT usuario_id)
        FROM public.acervo
    ) <> 1 THEN
        RAISE EXCEPTION
            'Quantidade de proprietarios incorreta';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM staging.mapeamento_livros
    ) <> 150 THEN
        RAISE EXCEPTION
            'Quantidade de mapeamentos incorreta';
    END IF;

    -- Validar a correspondencia individual.

    IF EXISTS (
        SELECT s.id_legado
        FROM staging.livros_importacao s

        LEFT JOIN staging.mapeamento_livros m
            ON m.id_legado = s.id_legado

        LEFT JOIN public.livros l
            ON l.id = m.livro_id

        LEFT JOIN public.acervo a
            ON a.livro_id = l.id
            AND a.id_legado = s.id_legado

        WHERE s.status_importacao IN (
            'VALIDADO',
            'PROCESSADO'
        )

        GROUP BY s.id_legado

        HAVING COUNT(a.id) <> 1
    ) THEN
        RAISE EXCEPTION
            'Correspondencia invalida no destino';
    END IF;

    -- Proteger o registro rejeitado.

    IF EXISTS (
        SELECT 1
        FROM staging.livros_importacao s
        WHERE s.status_importacao = 'REJEITADO'
        AND (
            EXISTS (
                SELECT 1
                FROM staging.mapeamento_livros m
                WHERE m.id_legado = s.id_legado
            )
            OR EXISTS (
                SELECT 1
                FROM public.acervo a
                WHERE a.id_legado = s.id_legado
            )
        )
    ) THEN
        RAISE EXCEPTION
            'Registro rejeitado encontrado no destino';
    END IF;

    -- Identificar registros aguardando finalizacao.

    SELECT COUNT(*)
    INTO v_validados
    FROM staging.livros_importacao
    WHERE status_importacao = 'VALIDADO';

    -- Finalizar exclusivamente registros validados.

    UPDATE staging.livros_importacao
    SET status_importacao = 'PROCESSADO'
    WHERE status_importacao = 'VALIDADO';

    GET DIAGNOSTICS v_atualizados = ROW_COUNT;

    IF v_atualizados <> v_validados THEN
        RAISE EXCEPTION
            'Quantidade atualizada incorreta';
    END IF;

    -- Validar o resultado antes do COMMIT.

    IF (
        SELECT COUNT(*)
        FROM staging.livros_importacao
        WHERE status_importacao = 'PROCESSADO'
    ) <> 150 THEN
        RAISE EXCEPTION
            'Quantidade final de processados incorreta';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM staging.livros_importacao
        WHERE status_importacao IN (
            'PENDENTE',
            'VALIDADO'
        )
    ) <> 0 THEN
        RAISE EXCEPTION
            'Existem registros nao finalizados';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM staging.vw_livros_tratados
    ) <> 150 THEN
        RAISE EXCEPTION
            'View de transformacao inconsistente';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM staging.vw_livros_tratados
        WHERE capa_base64 IS NOT NULL
    ) <> 2 THEN
        RAISE EXCEPTION
            'Capas Base64 nao preservadas';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM staging.vw_livros_tratados
        WHERE capa_url IS NOT NULL
    ) <> 148 THEN
        RAISE EXCEPTION
            'Capas externas nao preservadas';
    END IF;

    RAISE NOTICE
        'Registros atualizados: %',
        v_atualizados;

    RAISE NOTICE
        'Finalizacao ETL aprovada';

END;
$$;

COMMIT;

-- A consulta de auditoria original
-- deve permanecer abaixo deste ponto.

WITH auditoria AS (

    SELECT
        'Registros processados' AS teste,
        150 AS esperado,
        COUNT(*) AS encontrado
    FROM staging.livros_importacao
    WHERE status_importacao = 'PROCESSADO'

    UNION ALL

    SELECT 'Registros rejeitados', 1, COUNT(*)
    FROM staging.livros_importacao
    WHERE status_importacao = 'REJEITADO'

    UNION ALL

    SELECT 'Registros pendentes', 0, COUNT(*)
    FROM staging.livros_importacao
    WHERE status_importacao = 'PENDENTE'

    UNION ALL

    SELECT 'Registros aguardando processamento',
           0, COUNT(*)
    FROM staging.livros_importacao
    WHERE status_importacao = 'VALIDADO'

    UNION ALL

    SELECT 'Livros tratados', 150, COUNT(*)
    FROM staging.vw_livros_tratados

    UNION ALL

    SELECT 'Livros no acervo', 150, COUNT(*)
    FROM public.acervo

    UNION ALL

    SELECT 'Proprietarios',
           1, COUNT(DISTINCT usuario_id)
    FROM public.acervo

    UNION ALL

    SELECT 'Capas Base64 preservadas', 2, COUNT(*)
    FROM staging.vw_livros_tratados
    WHERE capa_base64 IS NOT NULL

    UNION ALL

    SELECT 'Capas URL preservadas', 148, COUNT(*)
    FROM public.acervo
    WHERE capa_url IS NOT NULL

    UNION ALL

    SELECT 'Registros rejeitados no acervo',
           0, COUNT(*)
    FROM staging.livros_importacao s
    INNER JOIN public.acervo ac
        ON ac.id_legado = s.id_legado
    WHERE s.status_importacao = 'REJEITADO'

)

SELECT
    teste,
    esperado,
    encontrado,

    CASE
        WHEN esperado = encontrado
        THEN 'APROVADO'
        ELSE 'REPROVADO'
    END AS resultado

FROM auditoria
ORDER BY teste;
