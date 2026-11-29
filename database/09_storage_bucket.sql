-- Projeto: Biblioteca Pessoal
-- Etapa: 3.7.2
-- Objetivo: Validacao do bucket de capas
--
-- Configuracao realizada pelo painel do Supabase:
-- Bucket: capas
-- Visibilidade: privada
-- Limite por arquivo: 5 MB
-- MIME types:
-- image/jpeg
-- image/png
-- image/webp
-- image/gif
--
-- Este arquivo possui apenas consultas de leitura.
-- Nao realiza upload nem altera objetos.

SELECT
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types,
    created_at
FROM storage.buckets
WHERE id = 'capas';

SELECT
    name AS bucket,

    file_size_limit AS limite_bytes,

    ROUND(
        file_size_limit::NUMERIC / 1024 / 1024,
        2
    ) AS limite_mib,

    CASE
        WHEN public = FALSE
        THEN 'PRIVADO'
        ELSE 'PUBLICO'
    END AS visibilidade

FROM storage.buckets

WHERE id = 'capas';

SELECT
    b.name AS bucket,
    UNNEST(b.allowed_mime_types) AS tipo_mime
FROM storage.buckets b
WHERE b.id = 'capas'
ORDER BY tipo_mime;

SELECT
    COUNT(*) AS total_objetos
FROM storage.objects
WHERE bucket_id = 'capas';

SELECT
    schemaname,
    tablename,
    policyname,
    roles,
    cmd,
    qual,
    with_check
FROM pg_policies
WHERE schemaname = 'storage'
  AND tablename = 'objects'
ORDER BY policyname;

SELECT
    COUNT(*) AS total_acervo,

    COUNT(*) FILTER (
        WHERE capa_url IS NOT NULL
    ) AS capas_externas,

    COUNT(*) FILTER (
        WHERE capa_path IS NOT NULL
    ) AS capas_storage,

    COUNT(*) FILTER (
        WHERE capa_url IS NULL
          AND capa_path IS NULL
    ) AS capas_pendentes

FROM public.acervo;

SELECT
    COUNT(*) AS capas_base64_preservadas
FROM staging.vw_livros_tratados
WHERE capa_base64 IS NOT NULL;

WITH testes AS (

    SELECT
        'Bucket criado' AS teste,
        1 AS esperado,
        COUNT(*) AS encontrado
    FROM storage.buckets
    WHERE id = 'capas'

    UNION ALL

    SELECT 'Bucket privado', 1, COUNT(*)
    FROM storage.buckets
    WHERE id = 'capas'
      AND public = FALSE

    UNION ALL

    SELECT 'Limite de arquivo configurado', 1, COUNT(*)
    FROM storage.buckets
    WHERE id = 'capas'
      AND file_size_limit IN (5000000, 5242880)

    UNION ALL

    SELECT 'Formatos permitidos corretos', 1, COUNT(*)
    FROM storage.buckets
    WHERE id = 'capas'
      AND allowed_mime_types @> ARRAY[
          'image/jpeg',
          'image/png',
          'image/webp',
          'image/gif'
      ]::TEXT[]
      AND CARDINALITY(allowed_mime_types) = 4

    UNION ALL

    SELECT 'Bucket sem objetos', 0, COUNT(*)
    FROM storage.objects
    WHERE bucket_id = 'capas'

    UNION ALL

    SELECT 'Total do acervo', 150, COUNT(*)
    FROM public.acervo

    UNION ALL

    SELECT 'Capas externas preservadas', 148, COUNT(*)
    FROM public.acervo
    WHERE capa_url IS NOT NULL

    UNION ALL

    SELECT 'Capas aguardando migracao', 2, COUNT(*)
    FROM public.acervo
    WHERE capa_url IS NULL
      AND capa_path IS NULL

    UNION ALL

    SELECT 'Capas Base64 preservadas', 2, COUNT(*)
    FROM staging.vw_livros_tratados
    WHERE capa_base64 IS NOT NULL

    UNION ALL

    SELECT 'Capas associadas ao Storage', 0, COUNT(*)
    FROM public.acervo
    WHERE capa_path IS NOT NULL

)

SELECT
    teste,
    esperado,
    encontrado,

    CASE
        WHEN esperado = encontrado
        THEN 'APROVADO'
        ELSE 'REPROVADO'
    END AS resultado,

    COUNT(*) OVER () AS total_testes,

    COUNT(*) FILTER (
        WHERE esperado = encontrado
    ) OVER () AS total_aprovados

FROM testes

ORDER BY teste;

