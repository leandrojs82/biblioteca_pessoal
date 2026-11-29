SELECT
    dados_originais ->> 'status' AS status,
    dados_originais ->> 'priority' AS prioridade,
    dados_originais ->> 'format' AS formato,
    COUNT(*) AS quantidade
FROM staging.livros_importacao
WHERE status_importacao = 'PENDENTE'
GROUP BY 1, 2, 3
ORDER BY quantidade DESC;

SELECT pg_input_is_valid(
    '49.90',
    'numeric(12,2)'
) AS valor_valido;

BEGIN;

CREATE OR REPLACE VIEW staging.vw_livros_tratados
WHERE status_importacao IN (
    'PENDENTE',
    'VALIDADO',
    'PROCESSADO'
)
AS

WITH dados AS (

    SELECT
        id_legado,

        NULLIF(BTRIM(dados_originais ->> 'title'), '')
            AS titulo,

        NULLIF(BTRIM(dados_originais ->> 'author'), '')
            AS autor_original,

        NULLIF(BTRIM(dados_originais ->> 'cat'), '')
            AS categoria,

        NULLIF(BTRIM(dados_originais ->> 'theme'), '')
            AS tema,

        NULLIF(BTRIM(dados_originais ->> 'order'), '')
            AS ordem_original,

        NULLIF(BTRIM(dados_originais ->> 'status'), '')
            AS status_original,

        NULLIF(BTRIM(dados_originais ->> 'priority'), '')
            AS prioridade_original,

        NULLIF(BTRIM(dados_originais ->> 'format'), '')
            AS formato,

        NULLIF(BTRIM(dados_originais ->> 'notes'), '')
            AS anotacoes,

        NULLIF(BTRIM(dados_originais ->> 'price'), '')
            AS preco_original,

        NULLIF(BTRIM(dados_originais ->> 'rating'), '')
            AS avaliacao_original,

        NULLIF(BTRIM(dados_originais ->> 'date'), '')
            AS data_original,

        NULLIF(BTRIM(dados_originais ->> 'link'), '')
            AS link,

        NULLIF(BTRIM(dados_originais ->> 'cover'), '')
            AS capa_original

    FROM staging.livros_importacao

    WHERE status_importacao IN (
        'PENDENTE',
        'VALIDADO'
    )
)

SELECT
    id_legado,
    titulo,
    autor_original,
    categoria,
    tema,

    CASE
        WHEN pg_input_is_valid(
            ordem_original, 'integer'
        )
        THEN ordem_original::INTEGER
        ELSE NULL
    END AS ordem_leitura,

    COALESCE(
        status_original,
        'Não iniciado'
    ) AS status_leitura,

    COALESCE(
        prioridade_original,
        'Normal'
    ) AS prioridade,

    formato,
    anotacoes,

    CASE
        WHEN pg_input_is_valid(
            preco_original, 'numeric(12,2)'
        )
        AND preco_original ~ '^[0-9]+(\.[0-9]{1,2})?$'
        THEN preco_original::NUMERIC(12,2)
        ELSE NULL
    END AS preco,

    CASE
        WHEN avaliacao_original ~ '^[1-5]$'
        THEN avaliacao_original::SMALLINT
        ELSE NULL
    END AS avaliacao,

    data_original,
    link,

    CASE
        WHEN capa_original ~* '^https?://'
        THEN capa_original
        ELSE NULL
    END AS capa_url,

    CASE
        WHEN capa_original LIKE 'data:image/%'
        THEN capa_original
        ELSE NULL
    END AS capa_base64,

    ordem_original,
    preco_original,
    avaliacao_original,
    capa_original

FROM dados;

REVOKE ALL ON staging.vw_livros_tratados
FROM PUBLIC, anon, authenticated;

COMMIT;

SELECT
    titulo,
    autor_original,
    categoria,
    ordem_leitura,
    status_leitura,
    prioridade,
    formato,
    preco,
    avaliacao
FROM staging.vw_livros_tratados
ORDER BY titulo
LIMIT 10;

SELECT COUNT(*) AS total_tratado
FROM staging.vw_livros_tratados;

SELECT
    COUNT(*) AS total,

    COUNT(*) FILTER (
        WHERE titulo IS NULL
    ) AS sem_titulo,

    COUNT(*) FILTER (
        WHERE autor_original IS NULL
    ) AS sem_autor,

    COUNT(*) FILTER (
        WHERE categoria IS NULL
    ) AS sem_categoria,

    COUNT(*) FILTER (
        WHERE ordem_original IS NOT NULL
        AND ordem_leitura IS NULL
    ) AS ordem_invalida,

    COUNT(*) FILTER (
        WHERE preco_original IS NOT NULL
        AND preco IS NULL
    ) AS preco_invalido,

    COUNT(*) FILTER (
        WHERE avaliacao_original IS NOT NULL
        AND avaliacao IS NULL
    ) AS avaliacao_invalida,

    COUNT(*) FILTER (
        WHERE capa_url IS NULL
        AND capa_base64 IS NULL
    ) AS capa_nao_reconhecida,

    COUNT(*) FILTER (
        WHERE data_original IS NOT NULL
    ) AS datas_a_conferir

FROM staging.vw_livros_tratados;

SELECT
    COUNT(*) AS total,

    COUNT(capa_url) AS capas_externas,

    COUNT(capa_base64) AS capas_base64,

    COUNT(*) FILTER (
        WHERE capa_url IS NULL
        AND capa_base64 IS NULL
    ) AS sem_capa

FROM staging.vw_livros_tratados;

SELECT
    has_table_privilege(
        'anon',
        'staging.vw_livros_tratados',
        'SELECT'
    ) AS anon_leitura,

    has_table_privilege(
        'authenticated',
        'staging.vw_livros_tratados',
        'SELECT'
    ) AS authenticated_leitura;

BEGIN;

DO $$
BEGIN

    IF (
        SELECT COUNT(*)
        FROM staging.vw_livros_tratados
    ) <> 150 THEN

        RAISE EXCEPTION
            'Quantidade inesperada de livros tratados.';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM staging.vw_livros_tratados
        WHERE titulo IS NULL
           OR autor_original IS NULL
           OR categoria IS NULL
           OR (
               ordem_original IS NOT NULL
               AND ordem_leitura IS NULL
           )
           OR (
               preco_original IS NOT NULL
               AND preco IS NULL
           )
           OR (
               avaliacao_original IS NOT NULL
               AND avaliacao IS NULL
           )
           OR (
               capa_url IS NULL
               AND capa_base64 IS NULL
           )
           OR data_original IS NOT NULL
           OR status_leitura <> 'Não iniciado'
           OR prioridade NOT IN ('Normal', 'Alta')
           OR formato IS DISTINCT FROM 'Kindle'
    ) THEN

        RAISE EXCEPTION
            'Foram encontradas inconsistencias nos dados.';

    END IF;

    UPDATE staging.livros_importacao s

    SET
        status_importacao = 'VALIDADO',
        motivo_rejeicao = NULL

    FROM staging.vw_livros_tratados v

    WHERE s.id_legado = v.id_legado
    AND s.status_importacao = 'PENDENTE';

END;
$$;

COMMIT;

SELECT
    status_importacao,
    COUNT(*) AS quantidade
FROM staging.livros_importacao
GROUP BY status_importacao
ORDER BY status_importacao;


SELECT COUNT(*)
FROM staging.vw_livros_tratados;

SELECT DISTINCT
    autor_original
FROM staging.vw_livros_tratados
WHERE autor_original ~* '(,|;|&|/|[[:space:]]e[[:space:]])'
ORDER BY autor_original;

