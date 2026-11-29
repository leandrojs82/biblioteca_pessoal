BEGIN;

CREATE TABLE IF NOT EXISTS
    staging.mapeamento_livros (

    id_legado TEXT PRIMARY KEY

        REFERENCES staging.livros_importacao (
            id_legado
        )
        ON DELETE RESTRICT,

    livro_id BIGINT NOT NULL UNIQUE

        REFERENCES public.livros (
            id
        )
        ON DELETE RESTRICT,

    criado_em TIMESTAMPTZ NOT NULL
        DEFAULT NOW()

);

ALTER TABLE staging.mapeamento_livros
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    staging.mapeamento_livros

FROM PUBLIC, anon, authenticated;

COMMIT;

BEGIN;

LOCK TABLE
    public.livros,
    staging.mapeamento_livros
IN SHARE ROW EXCLUSIVE MODE;

DO $$
DECLARE

    registro RECORD;

    novo_livro_id BIGINT;

    total_origem BIGINT;

    total_livros BIGINT;

    total_mapeamentos BIGINT;

    livros_inseridos INTEGER := 0;

BEGIN

    -- 1. Validar os dados de origem.

    SELECT COUNT(*)
    INTO total_origem
    FROM staging.vw_livros_tratados;

    IF total_origem <> 150 THEN

        RAISE EXCEPTION
            'Origem: esperado 150, encontrado %',
            total_origem;

    END IF;

    IF EXISTS (
        SELECT 1
        FROM staging.vw_livros_tratados
        WHERE id_legado IS NULL
           OR titulo IS NULL
           OR formato IS NULL
    ) THEN

        RAISE EXCEPTION
            'Existem registros com campos obrigatorios ausentes.';

    END IF;

    IF (
        SELECT COUNT(DISTINCT id_legado)
        FROM staging.vw_livros_tratados
    ) <> total_origem THEN

        RAISE EXCEPTION
            'Existem identificadores legados duplicados.';

    END IF;

    -- 2. Processar livros ainda nao mapeados.

    FOR registro IN

        SELECT
            v.id_legado,
            v.titulo,
            v.formato

        FROM staging.vw_livros_tratados v

        WHERE NOT EXISTS (
            SELECT 1
            FROM staging.mapeamento_livros m
            WHERE m.id_legado = v.id_legado
        )

        ORDER BY v.id_legado

    LOOP

        -- 3. Inserir o livro definitivo.

        INSERT INTO public.livros (
            titulo,
            formato
        )

        VALUES (
            registro.titulo,
            registro.formato
        )

        RETURNING id
        INTO novo_livro_id;

        -- 4. Registrar a correspondencia.

        INSERT INTO staging.mapeamento_livros (
            id_legado,
            livro_id
        )

        VALUES (
            registro.id_legado,
            novo_livro_id
        );

        livros_inseridos := livros_inseridos + 1;

    END LOOP;

    -- 5. Conferir as quantidades.

    SELECT COUNT(*)
    INTO total_livros
    FROM public.livros;

    SELECT COUNT(*)
    INTO total_mapeamentos
    FROM staging.mapeamento_livros;

    IF total_livros <> total_origem THEN

        RAISE EXCEPTION
            'Livros: esperado %, encontrado %',
            total_origem,
            total_livros;

    END IF;

    IF total_mapeamentos <> total_origem THEN

        RAISE EXCEPTION
            'Mapeamentos: esperado %, encontrado %',
            total_origem,
            total_mapeamentos;

    END IF;

    -- 6. Conferir a integridade dos dados.

    IF EXISTS (

        SELECT 1

        FROM staging.vw_livros_tratados v

        LEFT JOIN staging.mapeamento_livros m
            ON m.id_legado = v.id_legado

        LEFT JOIN public.livros l
            ON l.id = m.livro_id

        WHERE l.id IS NULL

           OR l.titulo IS DISTINCT FROM v.titulo

           OR l.formato IS DISTINCT FROM v.formato

    ) THEN

        RAISE EXCEPTION
            'Existem divergencias entre origem e destino.';

    END IF;

    RAISE NOTICE
        'Livros inseridos: %',
        livros_inseridos;

    RAISE NOTICE
        'Total de livros: %',
        total_livros;

    RAISE NOTICE
        'Total de mapeamentos: %',
        total_mapeamentos;

END;
$$;

COMMIT;