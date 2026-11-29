-- ETAPA 3.6.3
-- Extracao de dados JSON para a Staging Area.
-- O arquivo com dados reais e gerado localmente.

BEGIN;

INSERT INTO staging.livros_importacao (
    id_legado,
    dados_originais,
    arquivo_origem
)
SELECT
    elemento ->> 'id',
    elemento,
    'backup.json'
FROM jsonb_array_elements(
    '[]'::jsonb
) AS elemento
ON CONFLICT (id_legado)
DO NOTHING;

COMMIT;