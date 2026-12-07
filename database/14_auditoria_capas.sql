-- =====================================================
-- PROJETO: Biblioteca Pessoal
-- ARQUIVO: 14_auditoria_capas.sql
-- ETAPA: 3.7.6 - Auditoria das capas
-- VERSAO: 1.0
-- =====================================================
--
-- OBJETIVO:
-- Validar a consistencia entre PostgreSQL
-- e Supabase Storage.
--
-- OPERACAO:
-- Somente leitura.
--
-- ESCOPO:
-- Lote original de migracao de 150 livros.
--
-- =====================================================


WITH auditoria AS (

    SELECT
        '01 - Total de livros' AS indicador,
        COUNT(*) AS resultado,
        150 AS esperado
    FROM public.acervo

    UNION ALL

    SELECT
        '02 - Capas externas',
        COUNT(*),
        148
    FROM public.acervo
    WHERE capa_url IS NOT NULL

    UNION ALL

    SELECT
        '03 - Capas Storage',
        COUNT(*),
        2
    FROM public.acervo
    WHERE capa_path IS NOT NULL

    UNION ALL

    SELECT
        '04 - Capas pendentes',
        COUNT(*),
        0
    FROM public.acervo
    WHERE capa_url IS NULL
      AND capa_path IS NULL

    UNION ALL

    SELECT
        '05 - Referencias simultaneas',
        COUNT(*),
        0
    FROM public.acervo
    WHERE capa_url IS NOT NULL
      AND capa_path IS NOT NULL

    UNION ALL

    SELECT
        '06 - Referencias invalidas',
        COUNT(*),
        0
    FROM public.acervo a
    WHERE a.capa_path IS NOT NULL
      AND NOT EXISTS (
          SELECT 1
          FROM storage.objects o
          WHERE o.bucket_id = 'capas'
            AND o.name = a.capa_path
      )

    UNION ALL

    SELECT
        '07 - Arquivos orfaos',
        COUNT(*),
        0
    FROM storage.objects o
    WHERE o.bucket_id = 'capas'
      AND NOT EXISTS (
          SELECT 1
          FROM public.acervo a
          WHERE a.capa_path = o.name
      )

    UNION ALL

    SELECT
        '08 - Caminhos inconsistentes',
        COUNT(*),
        0
    FROM public.acervo a
    WHERE a.capa_path IS NOT NULL
      AND a.capa_path IS DISTINCT FROM CONCAT(
          a.usuario_id,
          '/',
          a.livro_id,
          '.jpg'
      )

    UNION ALL

    SELECT
        '09 - Objetos no Storage',
        COUNT(*),
        2
    FROM storage.objects
    WHERE bucket_id = 'capas'

    UNION ALL

    SELECT
        '10 - Total de bytes',
        COALESCE(
            SUM((metadata ->> 'size')::BIGINT),
            0
        ),
        142258
    FROM storage.objects
    WHERE bucket_id = 'capas'

    UNION ALL

    SELECT
        '11 - Base64 preservados',
        COUNT(*),
        2
    FROM staging.vw_livros_tratados
    WHERE capa_base64 IS NOT NULL

    UNION ALL

    SELECT
        '12 - Caminhos duplicados',
        COUNT(*),
        0
    FROM (
        SELECT capa_path
        FROM public.acervo
        WHERE capa_path IS NOT NULL
        GROUP BY capa_path
        HAVING COUNT(*) > 1
    ) duplicados

)

SELECT
    indicador,
    resultado,
    esperado,

    CASE
        WHEN resultado = esperado
        THEN 'APROVADO'
        ELSE 'REPROVADO'
    END AS status

FROM auditoria

ORDER BY indicador;