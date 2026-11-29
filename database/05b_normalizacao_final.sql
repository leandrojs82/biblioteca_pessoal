
BEGIN;

CREATE TEMP TABLE regras_autores (
    autor_original TEXT PRIMARY KEY,
    autores_normalizados TEXT[] NOT NULL
) ON COMMIT DROP;

INSERT INTO regras_autores VALUES

(
    'Andrew Bruce; Peter Bruce',
    ARRAY['Andrew Bruce', 'Peter Bruce']
),

(
    'Benjamin Bengfort; Jenny Kim',
    ARRAY['Benjamin Bengfort', 'Jenny Kim']
),

(
    'Dan Harris, Jeff Warren e Carlye Adler',
    ARRAY[
        'Dan Harris',
        'Jeff Warren',
        'Carlye Adler'
    ]
),

(
    'Daniel Gomes Ferrari; Leandro Nunes de Castro Silva',
    ARRAY[
        'Daniel Gomes Ferrari',
        'Leandro Nunes de Castro Silva'
    ]
),

(
    'Edições Câmara; André Rehbein Sather; Malena Rehbein Sather',
    ARRAY[
        'Edições Câmara',
        'André Rehbein Sather',
        'Malena Rehbein Sather'
    ]
),

(
    'Escola de Dados (Open Knowledge Brasil); Adriano Belisário Feitosa da Costa; Rodrigo Menegat; Marina Gama Cubas; Marília Gehrke',
    ARRAY[
        'Escola de Dados (Open Knowledge Brasil)',
        'Adriano Belisário Feitosa da Costa',
        'Rodrigo Menegat',
        'Marina Gama Cubas',
        'Marília Gehrke'
    ]
),

(
    'Fabrina Magalhães Pinto; Flávia Benevenuto',
    ARRAY[
        'Fabrina Magalhães Pinto',
        'Flávia Benevenuto'
    ]
),

(
    'Frances K. Hazlitt e Henry Hazlitt (org.)',
    ARRAY[
        'Frances K. Hazlitt',
        'Henry Hazlitt (org.)'
    ]
),

(
    'José Aurimar dos Santos Angelim; Mário Lúcio Gomes de Queiroz Pierre Júnior; Diêgo Pereira da Conceição',
    ARRAY[
        'José Aurimar dos Santos Angelim',
        'Mário Lúcio Gomes de Queiroz Pierre Júnior',
        'Diêgo Pereira da Conceição'
    ]
),

(
    'Jostein Gaarder; Victor Hellern; Henry Notaker',
    ARRAY[
        'Jostein Gaarder',
        'Victor Hellern',
        'Henry Notaker'
    ]
),

(
    'Phil Jackson; Hugh Delehanty',
    ARRAY[
        'Phil Jackson',
        'Hugh Delehanty'
    ]
),

(
    'Ryan Holiday e Stephen Hanselman',
    ARRAY[
        'Ryan Holiday',
        'Stephen Hanselman'
    ]
),

(
    'Sérgio Branco; Eduardo Magrani',
    ARRAY[
        'Sérgio Branco',
        'Eduardo Magrani'
    ]
),

(
    'Tom Fawcett; Foster Provost',
    ARRAY[
        'Tom Fawcett',
        'Foster Provost'
    ]
);

-- Verificar se todas as regras correspondem
-- aos textos existentes na origem.

DO $$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM regras_autores r
        WHERE NOT EXISTS (
            SELECT 1
            FROM staging.vw_livros_tratados v
            WHERE v.autor_original = r.autor_original
        )
    ) THEN

        RAISE EXCEPTION
            'Existem regras sem correspondencia na origem.';

    END IF;

END;
$$;

-- Remover os mapeamentos dos textos compostos.

DELETE FROM staging.mapeamento_autores m
USING regras_autores r
WHERE m.autor_original = r.autor_original;

-- Inserir os autores individualmente.

INSERT INTO staging.mapeamento_autores (
    autor_original,
    autor_normalizado,
    revisado,
    observacao
)
SELECT
    r.autor_original,
    BTRIM(a.nome),
    TRUE,
    'Separacao por regra explicita'
FROM regras_autores r

CROSS JOIN LATERAL
    UNNEST(r.autores_normalizados) AS a(nome)

ON CONFLICT (
    autor_original,
    autor_normalizado
)
DO UPDATE SET
    revisado = TRUE,
    observacao = EXCLUDED.observacao;

-- Preservar os demais textos de autoria.

UPDATE staging.mapeamento_autores m
SET
    revisado = TRUE,
    observacao = 'Autoria original preservada'
WHERE m.autor_original = m.autor_normalizado
AND NOT EXISTS (
    SELECT 1
    FROM regras_autores r
    WHERE r.autor_original = m.autor_original
);

-- Validar o total de mapeamentos.

DO $$
BEGIN

    IF (
        SELECT COUNT(*)
        FROM staging.mapeamento_autores
    ) <> 117 THEN

        RAISE EXCEPTION
            'Quantidade inesperada de mapeamentos.';

    END IF;

END;
$$;

COMMIT;

BEGIN;

CREATE OR REPLACE VIEW
    staging.vw_autores_normalizados

WITH (security_invoker = true)

AS

SELECT DISTINCT
    m.autor_normalizado AS nome

FROM staging.mapeamento_autores m

WHERE m.revisado = TRUE

AND EXISTS (
    SELECT 1
    FROM staging.vw_livros_tratados v
    WHERE v.autor_original = m.autor_original
);

REVOKE ALL ON
    staging.vw_autores_normalizados

FROM PUBLIC, anon, authenticated;

COMMIT;

SELECT *
FROM staging.vw_autores_normalizados
ORDER BY nome;

SELECT COUNT(*) AS total_autores
FROM staging.vw_autores_normalizados;

BEGIN;

CREATE OR REPLACE VIEW
    staging.vw_livro_autor

WITH (security_invoker = true)

AS

SELECT DISTINCT
    v.id_legado,
    m.autor_normalizado AS autor

FROM staging.vw_livros_tratados v

INNER JOIN staging.mapeamento_autores m
    ON m.autor_original = v.autor_original

WHERE m.revisado = TRUE;

REVOKE ALL ON staging.vw_livro_autor
FROM PUBLIC, anon, authenticated;

COMMIT;

SELECT
    COUNT(DISTINCT id_legado) AS total_livros,
    COUNT(DISTINCT autor) AS total_autores,
    COUNT(*) AS total_relacionamentos
FROM staging.vw_livro_autor;

SELECT
    v.id_legado,
    v.titulo
FROM staging.vw_livros_tratados v

WHERE NOT EXISTS (
    SELECT 1
    FROM staging.vw_livro_autor a
    WHERE a.id_legado = v.id_legado
);

BEGIN;

CREATE OR REPLACE VIEW
    staging.vw_autores_normalizados

WITH (security_invoker = true)

AS

SELECT DISTINCT
    m.autor_normalizado AS nome

FROM staging.mapeamento_autores m

WHERE m.revisado = TRUE

AND EXISTS (
    SELECT 1
    FROM staging.vw_livros_tratados v
    WHERE v.autor_original = m.autor_original
);

REVOKE ALL ON
    staging.vw_autores_normalizados
FROM PUBLIC, anon, authenticated;

COMMIT;

SELECT *
FROM staging.vw_autores_normalizados
ORDER BY nome;

SELECT COUNT(*) AS total_autores
FROM staging.vw_autores_normalizados;

BEGIN;

CREATE OR REPLACE VIEW
    staging.vw_livro_autor

WITH (security_invoker = true)

AS

SELECT DISTINCT
    v.id_legado,
    m.autor_normalizado AS autor

FROM staging.vw_livros_tratados v

INNER JOIN staging.mapeamento_autores m
    ON m.autor_original = v.autor_original

WHERE m.revisado = TRUE;

REVOKE ALL ON staging.vw_livro_autor
FROM PUBLIC, anon, authenticated;

COMMIT;

SELECT
    COUNT(DISTINCT id_legado) AS total_livros,
    COUNT(DISTINCT autor) AS total_autores,
    COUNT(*) AS total_relacionamentos
FROM staging.vw_livro_autor;

SELECT
    v.id_legado,
    v.titulo
FROM staging.vw_livros_tratados v
WHERE NOT EXISTS (
    SELECT 1
    FROM staging.vw_livro_autor a
    WHERE a.id_legado = v.id_legado
);

SELECT
    v.titulo,
    COUNT(*) AS quantidade_autores,

    STRING_AGG(
        a.autor,
        ' | '
        ORDER BY a.autor
    ) AS autores

FROM staging.vw_livro_autor a

INNER JOIN staging.vw_livros_tratados v
    ON v.id_legado = a.id_legado

GROUP BY v.id_legado, v.titulo

HAVING COUNT(*) > 1

ORDER BY quantidade_autores DESC,
         v.titulo;

