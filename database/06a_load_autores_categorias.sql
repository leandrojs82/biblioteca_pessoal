BEGIN;

LOCK TABLE
    public.autores,
    public.categorias
IN SHARE ROW EXCLUSIVE MODE;

-- Verificar a qualidade dos dados.

DO $$
BEGIN

    IF (
        SELECT COUNT(*)
        FROM staging.vw_categorias_normalizadas
    ) <> 14 THEN

        RAISE EXCEPTION
            'Quantidade incorreta de categorias.';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM staging.mapeamento_autores
        WHERE revisado = FALSE
    ) THEN

        RAISE EXCEPTION
            'Existem autores nao revisados.';

    END IF;

    IF (
        SELECT COUNT(DISTINCT id_legado)
        FROM staging.vw_livro_autor
    ) <> 150 THEN

        RAISE EXCEPTION
            'Existem livros sem autoria mapeada.';

    END IF;

END;
$$;

-- Carregar os autores.

INSERT INTO public.autores (nome)

SELECT v.nome

FROM staging.vw_autores_normalizados v

WHERE NOT EXISTS (
    SELECT 1
    FROM public.autores a
    WHERE a.nome = v.nome
)

ORDER BY v.nome;

-- Carregar as categorias.

INSERT INTO public.categorias (nome)

SELECT nome

FROM staging.vw_categorias_normalizadas

ORDER BY nome

ON CONFLICT (nome)
DO NOTHING;

COMMIT;

BEGIN;

LOCK TABLE
    public.autores,
    public.categorias
IN SHARE ROW EXCLUSIVE MODE;

-- Validacoes antes do carregamento.

DO $$
BEGIN

    IF (
        SELECT COUNT(*)
        FROM staging.vw_categorias_normalizadas
    ) <> 14 THEN

        RAISE EXCEPTION
            'Quantidade incorreta de categorias.';

    END IF;

    IF EXISTS (
        SELECT 1
        FROM staging.mapeamento_autores
        WHERE revisado = FALSE
    ) THEN

        RAISE EXCEPTION
            'Existem mapeamentos nao revisados.';

    END IF;

    IF (
        SELECT COUNT(DISTINCT id_legado)
        FROM staging.vw_livro_autor
    ) <> 150 THEN

        RAISE EXCEPTION
            'Quantidade incorreta de livros mapeados.';

    END IF;

END;
$$;

-- Carregar autores.

INSERT INTO public.autores (nome)

SELECT v.nome

FROM staging.vw_autores_normalizados v

WHERE NOT EXISTS (
    SELECT 1
    FROM public.autores a
    WHERE a.nome = v.nome
)

ORDER BY v.nome;

-- Carregar categorias.

INSERT INTO public.categorias (nome)

SELECT nome

FROM staging.vw_categorias_normalizadas

ORDER BY nome

ON CONFLICT (nome)
DO NOTHING;

-- Validacoes depois do carregamento.

DO $$
DECLARE

    autores_origem INTEGER;
    autores_destino INTEGER;
    categorias_origem INTEGER;
    categorias_destino INTEGER;

BEGIN

    SELECT COUNT(*)
    INTO autores_origem
    FROM staging.vw_autores_normalizados;

    SELECT COUNT(*)
    INTO autores_destino
    FROM public.autores;

    SELECT COUNT(*)
    INTO categorias_origem
    FROM staging.vw_categorias_normalizadas;

    SELECT COUNT(*)
    INTO categorias_destino
    FROM public.categorias;

    IF autores_origem <> autores_destino THEN

        RAISE EXCEPTION
            'Autores: esperado %, encontrado %',
            autores_origem,
            autores_destino;

    END IF;

    IF categorias_origem <> categorias_destino THEN

        RAISE EXCEPTION
            'Categorias: esperado %, encontrado %',
            categorias_origem,
            categorias_destino;

    END IF;

    IF EXISTS (
        SELECT nome
        FROM public.autores
        GROUP BY nome
        HAVING COUNT(*) > 1
    ) THEN

        RAISE EXCEPTION
            'Existem autores duplicados.';

    END IF;

    IF EXISTS (
        SELECT nome
        FROM staging.vw_autores_normalizados

        EXCEPT

        SELECT nome
        FROM public.autores
    ) THEN

        RAISE EXCEPTION
            'Existem autores nao carregados.';

    END IF;

    IF EXISTS (
        SELECT nome
        FROM staging.vw_categorias_normalizadas

        EXCEPT

        SELECT nome
        FROM public.categorias
    ) THEN

        RAISE EXCEPTION
            'Existem categorias nao carregadas.';

    END IF;

    RAISE NOTICE
        'Carregamento aprovado: % autores e % categorias.',
        autores_destino,
        categorias_destino;

END;
$$;

COMMIT;