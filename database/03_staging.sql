BEGIN;

CREATE SCHEMA IF NOT EXISTS staging;

REVOKE ALL ON SCHEMA staging
FROM PUBLIC, anon, authenticated;

CREATE TABLE IF NOT EXISTS staging.livros_importacao (
    id_legado TEXT PRIMARY KEY,

    dados_originais JSONB NOT NULL,

    arquivo_origem TEXT NOT NULL,

    status_importacao TEXT NOT NULL
        DEFAULT 'PENDENTE',

    motivo_rejeicao TEXT,

    importado_em TIMESTAMPTZ NOT NULL
        DEFAULT NOW(),

    CHECK (
        status_importacao IN (
            'PENDENTE',
            'VALIDADO',
            'REJEITADO',
            'PROCESSADO'
        )
    )
);

ALTER TABLE staging.livros_importacao
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE staging.livros_importacao
FROM PUBLIC, anon, authenticated;

COMMIT;

SELECT
    id_legado,
    dados_originais ->> 'title' AS titulo,
    dados_originais ->> 'author' AS autor,
    dados_originais ->> 'cat' AS categoria
FROM staging.livros_importacao;

SELECT
    schemaname,
    tablename,
    rowsecurity
FROM pg_tables
WHERE schemaname = 'staging';

SELECT
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'staging'
AND table_name = 'livros_importacao'
ORDER BY ordinal_position;

SELECT
    has_schema_privilege(
        'anon', 'staging', 'USAGE'
    ) AS anon_schema,

    has_schema_privilege(
        'authenticated', 'staging', 'USAGE'
    ) AS authenticated_schema,

    has_table_privilege(
        'anon',
        'staging.livros_importacao',
        'SELECT'
    ) AS anon_leitura,

    has_table_privilege(
        'authenticated',
        'staging.livros_importacao',
        'SELECT'
    ) AS authenticated_leitura;

SELECT COUNT(*) AS total
FROM staging.livros_importacao;

