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

