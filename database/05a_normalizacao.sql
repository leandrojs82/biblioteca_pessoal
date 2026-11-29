SELECT
    COUNT(*) AS total_livros,
    COUNT(DISTINCT autor_original) AS autores_distintos,
    COUNT(DISTINCT categoria) AS categorias_distintas
FROM staging.vw_livros_tratados;

SELECT
    autor_original,
    COUNT(*) AS quantidade_livros
FROM staging.vw_livros_tratados
GROUP BY autor_original
HAVING COUNT(*) > 1
ORDER BY quantidade_livros DESC,
         autor_original;

SELECT
    id_legado,
    titulo,
    autor_original
FROM staging.vw_livros_tratados
WHERE autor_original ~*
    '(,|;|&|/|[[:space:]]e[[:space:]]|[[:space:]]and[[:space:]])'
ORDER BY autor_original, titulo;

SELECT
    LOWER(BTRIM(autor_original)) AS nome_normalizado,
    STRING_AGG(
        DISTINCT autor_original,
        ' | '
    ) AS variacoes,
    COUNT(DISTINCT autor_original) AS quantidade
FROM staging.vw_livros_tratados
GROUP BY LOWER(BTRIM(autor_original))
HAVING COUNT(DISTINCT autor_original) > 1;

SELECT
    categoria,
    COUNT(*) AS quantidade_livros
FROM staging.vw_livros_tratados
GROUP BY categoria
ORDER BY quantidade_livros DESC;

BEGIN;

CREATE TABLE IF NOT EXISTS staging.mapeamento_autores (

    autor_original TEXT NOT NULL,

    autor_normalizado TEXT NOT NULL,

    revisado BOOLEAN NOT NULL DEFAULT FALSE,

    observacao TEXT,

    criado_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (
        autor_original,
        autor_normalizado
    ),

    CHECK (BTRIM(autor_original) <> ''),

    CHECK (BTRIM(autor_normalizado) <> '')
);

ALTER TABLE staging.mapeamento_autores
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE staging.mapeamento_autores
FROM PUBLIC, anon, authenticated;

COMMIT;

INSERT INTO staging.mapeamento_autores (
    autor_original,
    autor_normalizado,
    revisado,
    observacao
)

SELECT DISTINCT
    v.autor_original,
    v.autor_original,
    FALSE,
    'Mapeamento inicial'

FROM staging.vw_livros_tratados v

WHERE v.autor_original IS NOT NULL

AND NOT EXISTS (

    SELECT 1
    FROM staging.mapeamento_autores m
    WHERE m.autor_original = v.autor_original

)

ON CONFLICT (
    autor_original,
    autor_normalizado
)
DO NOTHING;

SELECT DISTINCT
    autor_original,
    autor_original,
    FALSE,
    'Mapeamento inicial'
FROM staging.vw_livros_tratados
WHERE autor_original IS NOT NULL

ON CONFLICT (
    autor_original,
    autor_normalizado
)
DO NOTHING;

SELECT
    autor_original,
    autor_normalizado,
    revisado
FROM staging.mapeamento_autores
ORDER BY autor_original;

BEGIN;

CREATE OR REPLACE VIEW
    staging.vw_categorias_normalizadas

WITH (security_invoker = true)

AS

SELECT DISTINCT
    categoria AS nome
FROM staging.vw_livros_tratados
WHERE categoria IS NOT NULL;

REVOKE ALL ON
    staging.vw_categorias_normalizadas
FROM PUBLIC, anon, authenticated;

COMMIT;

SELECT *
FROM staging.vw_categorias_normalizadas
ORDER BY nome;

SELECT COUNT(*) AS total_categorias
FROM staging.vw_categorias_normalizadas;

SELECT
    COUNT(DISTINCT v.autor_original)
        AS autores_origem,

    COUNT(DISTINCT m.autor_original)
        AS autores_mapeados

FROM staging.vw_livros_tratados v

LEFT JOIN staging.mapeamento_autores m
    ON m.autor_original = v.autor_original;

SELECT DISTINCT
    v.autor_original
FROM staging.vw_livros_tratados v
LEFT JOIN staging.mapeamento_autores m
    ON m.autor_original = v.autor_original
WHERE m.autor_original IS NULL;

SELECT
    has_table_privilege(
        'anon',
        'staging.mapeamento_autores',
        'SELECT'
    ) AS anon_autores,

    has_table_privilege(
        'authenticated',
        'staging.mapeamento_autores',
        'SELECT'
    ) AS authenticated_autores,

    has_table_privilege(
        'anon',
        'staging.vw_categorias_normalizadas',
        'SELECT'
    ) AS anon_categorias,

    has_table_privilege(
        'authenticated',
        'staging.vw_categorias_normalizadas',
        'SELECT'
    ) AS authenticated_categorias;

SELECT COUNT(*) AS total_mapeamentos
FROM staging.mapeamento_autores;

