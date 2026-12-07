-- =====================================================
-- Projeto: Biblioteca Pessoal
-- Etapa: 3.7.5 - Validacao do Supabase Storage
-- Arquivo: 12_validacao_storage.sql
-- Finalidade: Auditoria das capas armazenadas
-- Operacao: Somente leitura
-- =====================================================


-- 1. Validar as configuracoes do bucket

SELECT
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
FROM storage.buckets
WHERE id = 'capas';


-- 2. Listar os objetos armazenados

SELECT
    name AS caminho_objeto,
    metadata ->> 'size' AS tamanho_bytes,
    metadata ->> 'mimetype' AS tipo_mime,
    created_at
FROM storage.objects
WHERE bucket_id = 'capas'
ORDER BY name;


-- 3. Auditoria quantitativa

SELECT
    COUNT(*) AS total_objetos,

    COUNT(*) FILTER (
        WHERE name NOT LIKE '%/%'
    ) AS objetos_na_raiz,

    COALESCE(
        SUM((metadata ->> 'size')::BIGINT),
        0
    ) AS total_bytes

FROM storage.objects
WHERE bucket_id = 'capas';


-- 4. Conciliar as capas com os registros do acervo

SELECT
    a.livro_id,
    l.titulo,
    o.name AS caminho_storage,
    o.metadata ->> 'size' AS tamanho_bytes,
    o.metadata ->> 'mimetype' AS tipo_mime,

    CASE
        WHEN o.id IS NOT NULL THEN 'LOCALIZADO'
        ELSE 'NAO LOCALIZADO'
    END AS status_validacao

FROM public.acervo a

INNER JOIN public.livros l
    ON l.id = a.livro_id

INNER JOIN staging.vw_livros_tratados v
    ON v.id_legado = a.id_legado

LEFT JOIN storage.objects o
    ON o.bucket_id = 'capas'
    AND o.name = CONCAT(
        a.usuario_id,
        '/',
        a.livro_id,
        '.jpg'
    )

WHERE v.capa_base64 IS NOT NULL

ORDER BY a.livro_id;


-- 5. Validar o estado atual do acervo

SELECT
    COUNT(*) AS total_livros,

    COUNT(*) FILTER (
        WHERE capa_url IS NOT NULL
    ) AS capas_externas,

    COUNT(*) FILTER (
        WHERE capa_path IS NOT NULL
    ) AS capas_associadas,

    COUNT(*) FILTER (
        WHERE capa_url IS NULL
          AND capa_path IS NULL
    ) AS capas_pendentes

FROM public.acervo;