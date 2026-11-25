BEGIN;

CREATE TABLE public.usuarios (
    id UUID PRIMARY KEY
        REFERENCES auth.users(id)
        ON DELETE CASCADE,

    nome TEXT,

    criado_em TIMESTAMPTZ
        NOT NULL DEFAULT NOW()
);

CREATE TABLE public.livros (
    id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    titulo TEXT NOT NULL
        CHECK (BTRIM(titulo) <> ''),

    isbn VARCHAR(13),
    editora TEXT,
    ano_publicacao INTEGER,
    edicao TEXT,
    formato TEXT,

    criado_em TIMESTAMPTZ
        NOT NULL DEFAULT NOW()
);

CREATE TABLE public.autores (
    id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    nome TEXT NOT NULL
        CHECK (BTRIM(nome) <> '')
);

CREATE TABLE public.categorias (
    id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    nome TEXT NOT NULL UNIQUE
        CHECK (BTRIM(nome) <> '')
);

CREATE TABLE public.livro_autor (
    livro_id BIGINT NOT NULL
        REFERENCES public.livros(id)
        ON DELETE CASCADE,

    autor_id BIGINT NOT NULL
        REFERENCES public.autores(id)
        ON DELETE RESTRICT,

    PRIMARY KEY (livro_id, autor_id)
);

CREATE TABLE public.livro_categoria (
    livro_id BIGINT NOT NULL
        REFERENCES public.livros(id)
        ON DELETE CASCADE,

    categoria_id BIGINT NOT NULL
        REFERENCES public.categorias(id)
        ON DELETE RESTRICT,

    PRIMARY KEY (livro_id, categoria_id)
);

CREATE TABLE public.acervo (
    id BIGINT GENERATED ALWAYS AS IDENTITY
        PRIMARY KEY,

    usuario_id UUID NOT NULL
        REFERENCES public.usuarios(id)
        ON DELETE CASCADE,

    livro_id BIGINT NOT NULL
        REFERENCES public.livros(id)
        ON DELETE RESTRICT,

    id_legado TEXT,

    tema TEXT,
    ordem_leitura INTEGER,
    status_leitura TEXT NOT NULL
        DEFAULT 'Não iniciado',

    prioridade TEXT DEFAULT 'Normal',

    avaliacao SMALLINT
        CHECK (avaliacao BETWEEN 1 AND 5),

    favorito BOOLEAN NOT NULL DEFAULT FALSE,

    anotacoes TEXT,

    preco NUMERIC(12,2)
        CHECK (preco >= 0),

    link TEXT,

    capa_url TEXT,
    capa_path TEXT,

    data_aquisicao DATE,
    data_inicio DATE,
    data_conclusao DATE,

    criado_em TIMESTAMPTZ
        NOT NULL DEFAULT NOW(),

    atualizado_em TIMESTAMPTZ
        NOT NULL DEFAULT NOW(),

    UNIQUE (usuario_id, livro_id),
    UNIQUE (usuario_id, id_legado),

    CHECK (
        data_conclusao IS NULL
        OR data_inicio IS NULL
        OR data_conclusao >= data_inicio
    )
);

CREATE INDEX idx_livro_autor_autor
    ON public.livro_autor (autor_id);

CREATE INDEX idx_livro_categoria_categoria
    ON public.livro_categoria (categoria_id);

CREATE INDEX idx_acervo_livro
    ON public.acervo (livro_id);

CREATE INDEX idx_acervo_usuario_status
    ON public.acervo (usuario_id, status_leitura);

CREATE INDEX idx_acervo_usuario_prioridade
    ON public.acervo (usuario_id, prioridade);


CREATE OR REPLACE FUNCTION
    public.atualizar_data_modificacao()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.atualizado_em = NOW();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_acervo_atualizado_em
BEFORE UPDATE ON public.acervo
FOR EACH ROW
EXECUTE FUNCTION
    public.atualizar_data_modificacao();


ALTER TABLE public.usuarios
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.livros
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.autores
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.categorias
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.livro_autor
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.livro_categoria
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.acervo
    ENABLE ROW LEVEL SECURITY;

COMMIT;

