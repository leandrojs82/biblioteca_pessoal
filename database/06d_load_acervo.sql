BEGIN;

-- Proteger os dados durante a migracao.

LOCK TABLE
    public.usuarios,
    public.livros,
    staging.livros_importacao,
    staging.mapeamento_livros
IN SHARE MODE;

LOCK TABLE public.acervo
IN SHARE ROW EXCLUSIVE MODE;

DO $$
DECLARE

    v_usuario_id UUID :=
        'UUID_DO_PROPRIETARIO'::UUID;

    v_total_origem BIGINT;

    v_total_acervo BIGINT;

    v_inseridos BIGINT;

BEGIN

    -- 1. Validar o usuario proprietario.

    IF NOT EXISTS (
        SELECT 1
        FROM public.usuarios
        WHERE id = v_usuario_id
    ) THEN

        RAISE EXCEPTION
            'Usuario proprietario nao encontrado.';

    END IF;

    -- 2. Validar a quantidade de livros.

    SELECT COUNT(*)
    INTO v_total_origem
    FROM staging.vw_livros_tratados;

    IF v_total_origem <> 150 THEN

        RAISE EXCEPTION
            'Origem: esperado 150, encontrado %',
            v_total_origem;

    END IF;

    -- 3. Validar os mapeamentos.

    IF EXISTS (

        SELECT 1

        FROM staging.vw_livros_tratados v

        LEFT JOIN staging.mapeamento_livros m
            ON m.id_legado = v.id_legado

        WHERE m.livro_id IS NULL

    ) THEN

        RAISE EXCEPTION
            'Existem livros sem mapeamento.';

    END IF;

    -- 4. Impedir carregamento em usuario incorreto.

    IF EXISTS (
        SELECT 1
        FROM public.acervo
        WHERE usuario_id <> v_usuario_id
    ) THEN

        RAISE EXCEPTION
            'Existem registros associados a outro usuario.';

    END IF;

    -- 5. Impedir perda de datas nao tratadas.

    IF EXISTS (
        SELECT 1
        FROM staging.vw_livros_tratados
        WHERE data_original IS NOT NULL
    ) THEN

        RAISE EXCEPTION
            'Existem datas que precisam de tratamento.';

    END IF;

    -- 6. Carregar o acervo pessoal.

    INSERT INTO public.acervo (

        usuario_id,
        livro_id,
        id_legado,
        tema,
        ordem_leitura,
        status_leitura,
        prioridade,
        avaliacao,
        favorito,
        anotacoes,
        preco,
        link,
        capa_url,
        capa_path,
        data_aquisicao

    )

    SELECT

        v_usuario_id,
        m.livro_id,
        v.id_legado,
        v.tema,
        v.ordem_leitura,
        v.status_leitura,
        v.prioridade,
        v.avaliacao,
        FALSE,
        v.anotacoes,
        v.preco,
        v.link,
        v.capa_url,
        NULL,
        NULL

    FROM staging.vw_livros_tratados v

    INNER JOIN staging.mapeamento_livros m
        ON m.id_legado = v.id_legado

    ON CONFLICT (usuario_id, id_legado)
    DO NOTHING;

    GET DIAGNOSTICS
        v_inseridos = ROW_COUNT;

    -- 7. Validar a quantidade carregada.

    SELECT COUNT(*)
    INTO v_total_acervo
    FROM public.acervo
    WHERE usuario_id = v_usuario_id;

    IF v_total_acervo <> v_total_origem THEN

        RAISE EXCEPTION
            'Acervo: esperado %, encontrado %',
            v_total_origem,
            v_total_acervo;

    END IF;

    -- 8. Comparar origem e destino.

    IF EXISTS (

        SELECT 1

        FROM staging.vw_livros_tratados v

        INNER JOIN staging.mapeamento_livros m
            ON m.id_legado = v.id_legado

        LEFT JOIN public.acervo ac
            ON ac.usuario_id = v_usuario_id
           AND ac.id_legado = v.id_legado

        WHERE ac.id IS NULL

           OR ac.livro_id
              IS DISTINCT FROM m.livro_id

           OR ac.tema
              IS DISTINCT FROM v.tema

           OR ac.ordem_leitura
              IS DISTINCT FROM v.ordem_leitura

           OR ac.status_leitura
              IS DISTINCT FROM v.status_leitura

           OR ac.prioridade
              IS DISTINCT FROM v.prioridade

           OR ac.avaliacao
              IS DISTINCT FROM v.avaliacao

           OR ac.anotacoes
              IS DISTINCT FROM v.anotacoes

           OR ac.preco
              IS DISTINCT FROM v.preco

           OR ac.link
              IS DISTINCT FROM v.link

           OR ac.capa_url
              IS DISTINCT FROM v.capa_url

           OR ac.favorito IS DISTINCT FROM FALSE

           OR ac.capa_path IS NOT NULL

           OR ac.data_aquisicao IS NOT NULL

    ) THEN

        RAISE EXCEPTION
            'Existem divergencias entre origem e acervo.';

    END IF;

    RAISE NOTICE
        'Novos registros inseridos: %',
        v_inseridos;

    RAISE NOTICE
        'Total de livros no acervo: %',
        v_total_acervo;

END;
$$;

COMMIT;