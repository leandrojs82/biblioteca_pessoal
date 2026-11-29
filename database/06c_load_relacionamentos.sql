BEGIN;

-- Proteger as tabelas durante o carregamento.

LOCK TABLE
    public.livros,
    public.autores,
    public.categorias,
    staging.mapeamento_livros,
    staging.mapeamento_autores,
    staging.livros_importacao
IN SHARE MODE;

LOCK TABLE
    public.livro_autor,
    public.livro_categoria
IN SHARE ROW EXCLUSIVE MODE;

-- 1. Preparar os relacionamentos livro-autor.

CREATE TEMP TABLE tmp_livro_autor
ON COMMIT DROP
AS

SELECT
    m.livro_id,
    a.id AS autor_id

FROM staging.vw_livro_autor v

LEFT JOIN staging.mapeamento_livros m
    ON m.id_legado = v.id_legado

LEFT JOIN public.autores a
    ON a.nome = v.autor;

-- 2. Preparar os relacionamentos livro-categoria.

CREATE TEMP TABLE tmp_livro_categoria
ON COMMIT DROP
AS

SELECT
    m.livro_id,
    c.id AS categoria_id

FROM staging.vw_livros_tratados v

LEFT JOIN staging.mapeamento_livros m
    ON m.id_legado = v.id_legado

LEFT JOIN public.categorias c
    ON c.nome = v.categoria;

-- 3. Validar os dados antes do carregamento.

DO $$
BEGIN

    IF (
        SELECT COUNT(*)
        FROM tmp_livro_autor
    ) <> 171 THEN

        RAISE EXCEPTION
            'Quantidade incorreta de relacionamentos livro-autor.';

    END IF;

    IF (
        SELECT COUNT(*)
        FROM tmp_livro_categoria
    ) <> 150 THEN

        RAISE EXCEPTION
            'Quantidade incorreta de relacionamentos livro-categoria.';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM tmp_livro_autor
        WHERE livro_id IS NULL
           OR autor_id IS NULL
    ) THEN

        RAISE EXCEPTION
            'Existem referencias de autores ausentes.';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM tmp_livro_categoria
        WHERE livro_id IS NULL
           OR categoria_id IS NULL
    ) THEN

        RAISE EXCEPTION
            'Existem referencias de categorias ausentes.';

    END IF;

    IF EXISTS (
        SELECT livro_id, autor_id
        FROM tmp_livro_autor
        GROUP BY livro_id, autor_id
        HAVING COUNT(*) > 1
    ) THEN

        RAISE EXCEPTION
            'Existem relacionamentos livro-autor duplicados na origem.';

    END IF;

    IF EXISTS (
        SELECT livro_id, categoria_id
        FROM tmp_livro_categoria
        GROUP BY livro_id, categoria_id
        HAVING COUNT(*) > 1
    ) THEN

        RAISE EXCEPTION
            'Existem relacionamentos livro-categoria duplicados na origem.';

    END IF;

END;
$$;

-- 4. Carregar os relacionamentos livro-autor.

INSERT INTO public.livro_autor (
    livro_id,
    autor_id
)

SELECT
    livro_id,
    autor_id

FROM tmp_livro_autor

ON CONFLICT (livro_id, autor_id)
DO NOTHING;

-- 5. Carregar os relacionamentos livro-categoria.

INSERT INTO public.livro_categoria (
    livro_id,
    categoria_id
)

SELECT
    livro_id,
    categoria_id

FROM tmp_livro_categoria

ON CONFLICT (livro_id, categoria_id)
DO NOTHING;

-- 6. Validar os resultados.

DO $$
DECLARE

    total_autores BIGINT;
    total_categorias BIGINT;

BEGIN

    SELECT COUNT(*)
    INTO total_autores
    FROM public.livro_autor;

    SELECT COUNT(*)
    INTO total_categorias
    FROM public.livro_categoria;

    IF total_autores <> 171 THEN

        RAISE EXCEPTION
            'Livro-autor: esperado 171, encontrado %',
            total_autores;

    END IF;

    IF total_categorias <> 150 THEN

        RAISE EXCEPTION
            'Livro-categoria: esperado 150, encontrado %',
            total_categorias;

    END IF;

    -- Conferir relacionamentos ausentes.

    IF EXISTS (

        SELECT livro_id, autor_id
        FROM tmp_livro_autor

        EXCEPT

        SELECT livro_id, autor_id
        FROM public.livro_autor

    ) THEN

        RAISE EXCEPTION
            'Existem relacionamentos livro-autor nao carregados.';

    END IF;

    IF EXISTS (

        SELECT livro_id, categoria_id
        FROM tmp_livro_categoria

        EXCEPT

        SELECT livro_id, categoria_id
        FROM public.livro_categoria

    ) THEN

        RAISE EXCEPTION
            'Existem relacionamentos livro-categoria nao carregados.';

    END IF;

    -- Conferir a cobertura de todos os livros.

    IF EXISTS (

        SELECT 1
        FROM public.livros l

        WHERE NOT EXISTS (
            SELECT 1
            FROM public.livro_autor a
            WHERE a.livro_id = l.id
        )

        OR NOT EXISTS (
            SELECT 1
            FROM public.livro_categoria c
            WHERE c.livro_id = l.id
        )

    ) THEN

        RAISE EXCEPTION
            'Existem livros sem autor ou categoria.';

    END IF;

    RAISE NOTICE
        'Carregamento aprovado: % relacoes livro-autor.',
        total_autores;

    RAISE NOTICE
        'Carregamento aprovado: % relacoes livro-categoria.',
        total_categorias;

END;
$$;

COMMIT;