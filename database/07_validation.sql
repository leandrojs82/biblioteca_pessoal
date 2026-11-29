SELECT 'Registros brutos' AS indicador,
       COUNT(*) AS quantidade
FROM staging.livros_importacao

UNION ALL

SELECT 'Registros validados', COUNT(*)
FROM staging.livros_importacao
WHERE status_importacao IN ('VALIDADO', 'PROCESSADO')

UNION ALL

SELECT 'Registros rejeitados', COUNT(*)
FROM staging.livros_importacao
WHERE status_importacao = 'REJEITADO'

UNION ALL

SELECT 'Mapeamentos de autores', COUNT(*)
FROM staging.mapeamento_autores

UNION ALL

SELECT 'Autores', COUNT(*)
FROM public.autores

UNION ALL

SELECT 'Categorias', COUNT(*)
FROM public.categorias

UNION ALL

SELECT 'Livros', COUNT(*)
FROM public.livros

UNION ALL

SELECT 'Mapeamentos de livros', COUNT(*)
FROM staging.mapeamento_livros

UNION ALL

SELECT 'Relacionamentos livro-autor', COUNT(*)
FROM public.livro_autor

UNION ALL

SELECT 'Relacionamentos livro-categoria', COUNT(*)
FROM public.livro_categoria

UNION ALL

SELECT 'Acervo pessoal', COUNT(*)
FROM public.acervo;


WITH testes AS (

    SELECT
        'Volume' AS dimensao,
        'Registros brutos' AS teste,
        151 AS esperado,
        COUNT(*) AS encontrado
    FROM staging.livros_importacao

    UNION ALL

    SELECT 'Volume', 'Registros validados',
           150, COUNT(*)
    FROM staging.livros_importacao
    WHERE status_importacao IN ('VALIDADO', 'PROCESSADO')

    UNION ALL

    SELECT 'Volume', 'Registros rejeitados',
           1, COUNT(*)
    FROM staging.livros_importacao
    WHERE status_importacao = 'REJEITADO'

    UNION ALL

    SELECT 'Volume', 'Livros',
           150, COUNT(*)
    FROM public.livros

    UNION ALL

    SELECT 'Volume', 'Autores',
           116, COUNT(*)
    FROM public.autores

    UNION ALL

    SELECT 'Volume', 'Categorias',
           14, COUNT(*)
    FROM public.categorias

    UNION ALL

    SELECT 'Volume', 'Mapeamentos de autores',
           118, COUNT(*)
    FROM staging.mapeamento_autores

    UNION ALL

    SELECT 'Volume', 'Mapeamentos de livros',
           150, COUNT(*)
    FROM staging.mapeamento_livros

    UNION ALL

    SELECT 'Volume', 'Relacionamentos livro-autor',
           171, COUNT(*)
    FROM public.livro_autor

    UNION ALL

    SELECT 'Volume', 'Relacionamentos livro-categoria',
           150, COUNT(*)
    FROM public.livro_categoria

    UNION ALL

    SELECT 'Volume', 'Acervo pessoal',
           150, COUNT(*)
    FROM public.acervo

    UNION ALL

    SELECT 'Completude', 'Livros incompletos',
           0, COUNT(*)
    FROM public.livros
    WHERE titulo IS NULL
       OR BTRIM(titulo) = ''
       OR formato IS NULL
       OR BTRIM(formato) = ''

    UNION ALL

    SELECT 'Completude', 'Acervo incompleto',
           0, COUNT(*)
    FROM public.acervo
    WHERE usuario_id IS NULL
       OR livro_id IS NULL
       OR id_legado IS NULL
       OR BTRIM(id_legado) = ''
       OR status_leitura IS NULL
       OR prioridade IS NULL

    UNION ALL

    SELECT 'Unicidade', 'Identificadores legados',
           150, COUNT(DISTINCT id_legado)
    FROM public.acervo

    UNION ALL

    SELECT 'Unicidade', 'Livros distintos no acervo',
           150, COUNT(DISTINCT livro_id)
    FROM public.acervo

    UNION ALL

    SELECT 'Unicidade', 'Autores distintos',
           116, COUNT(DISTINCT LOWER(BTRIM(nome)))
    FROM public.autores

    UNION ALL

    SELECT 'Unicidade', 'Categorias distintas',
           14, COUNT(DISTINCT LOWER(BTRIM(nome)))
    FROM public.categorias

    UNION ALL

    SELECT 'Consistencia', 'Proprietarios',
           1, COUNT(DISTINCT usuario_id)
    FROM public.acervo

    UNION ALL

    SELECT 'Consistencia', 'Livros sem autores',
           0, COUNT(*)
    FROM public.livros l
    WHERE NOT EXISTS (
        SELECT 1
        FROM public.livro_autor la
        WHERE la.livro_id = l.id
    )

    UNION ALL

    SELECT 'Consistencia', 'Livros sem categorias',
           0, COUNT(*)
    FROM public.livros l
    WHERE NOT EXISTS (
        SELECT 1
        FROM public.livro_categoria lc
        WHERE lc.livro_id = l.id
    )

    UNION ALL

    SELECT 'Consistencia', 'Mapeamentos pendentes',
           0, COUNT(*)
    FROM staging.mapeamento_autores
    WHERE revisado = FALSE

    UNION ALL

    SELECT 'Consistencia', 'Rejeitados no acervo',
           0, COUNT(*)
    FROM staging.livros_importacao s
    INNER JOIN public.acervo ac
        ON ac.id_legado = s.id_legado
    WHERE s.status_importacao = 'REJEITADO'

    UNION ALL

    SELECT 'Validade', 'Status inicial de leitura',
           150, COUNT(*)
    FROM public.acervo
    WHERE status_leitura = 'Não iniciado'

    UNION ALL

    SELECT 'Validade', 'Prioridade Normal',
           140, COUNT(*)
    FROM public.acervo
    WHERE prioridade = 'Normal'

    UNION ALL

    SELECT 'Validade', 'Prioridade Alta',
           10, COUNT(*)
    FROM public.acervo
    WHERE prioridade = 'Alta'

    UNION ALL

    SELECT 'Validade', 'Formato Kindle',
           150, COUNT(*)
    FROM public.livros
    WHERE formato = 'Kindle'

    UNION ALL

    SELECT 'Validade', 'Avaliacoes invalidas',
           0, COUNT(*)
    FROM public.acervo
    WHERE avaliacao NOT BETWEEN 1 AND 5

    UNION ALL

    SELECT 'Validade', 'Precos negativos',
           0, COUNT(*)
    FROM public.acervo
    WHERE preco < 0

    UNION ALL

    SELECT 'Exatidao', 'Capas URL preservadas',
           148, COUNT(*)
    FROM public.acervo
    WHERE capa_url IS NOT NULL

    UNION ALL

    SELECT 'Exatidao', 'Capas Base64 na staging',
           2, COUNT(*)
    FROM staging.vw_livros_tratados
    WHERE capa_base64 IS NOT NULL

    UNION ALL

    SELECT 'Exatidao', 'Capas pendentes',
           2, COUNT(*)
    FROM public.acervo
    WHERE capa_url IS NULL
      AND capa_path IS NULL

    UNION ALL

    SELECT 'Exatidao', 'Livros ausentes no destino',
           0, COUNT(*)
    FROM (
        SELECT id_legado
        FROM staging.vw_livros_tratados

        EXCEPT

        SELECT id_legado
        FROM public.acervo
    ) divergencias

    UNION ALL

    SELECT 'Exatidao', 'Livros ausentes na origem',
           0, COUNT(*)
    FROM (
        SELECT id_legado
        FROM public.acervo

        EXCEPT

        SELECT id_legado
        FROM staging.vw_livros_tratados
    ) divergencias

    UNION ALL

    SELECT 'Atualidade', 'Inconsistencias temporais',
           0, COUNT(*)
    FROM public.acervo
    WHERE criado_em IS NULL
       OR atualizado_em IS NULL
       OR atualizado_em < criado_em
       OR criado_em > NOW()
       OR atualizado_em > NOW()

)

SELECT
    dimensao,
    teste,
    esperado,
    encontrado,

    CASE
        WHEN esperado = encontrado
        THEN 'APROVADO'
        ELSE 'REPROVADO'
    END AS resultado,

    COUNT(*) OVER () AS total_testes,

    COUNT(*) FILTER (
        WHERE esperado = encontrado
    ) OVER () AS total_aprovados,

    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE esperado = encontrado
        ) OVER ()
        / NULLIF(COUNT(*) OVER (), 0),
        2
    ) AS percentual_aprovacao

FROM testes
ORDER BY dimensao, teste;