-- Ruas do centro de Campo Mourao/PR (Overture Maps, release 2026-08-19.0): os mesmos 40 trechos de lib/data/trechos_demo_gerado.dart.
--
-- Projeto publicado: colar no SQL Editor do painel e rodar (o editor
-- usa a role postgres, que pode gravar em trechos). Supabase local: o
-- `supabase start` / `supabase db reset` aplica este arquivo sozinho.
-- Rodar de novo atualiza as linhas em vez de duplicar.
insert into public.trechos
  (id, via, classe, geometria, centroide_lat, centroide_lng, geohash_consulta, release)
values
  ('gers:f231bb87-2926-407e-8aa6-6fdb951a93bf', 'Avenida Capitão Índio Bandeira', 'secondary', '[[-24.0422825,-52.3763726],[-24.0428845,-52.3771757]]'::jsonb, -24.0425835, -52.3767742, '6gdz0p', '2026-08-19.0'),
  ('gers:943b5755-5ad8-4171-9c3a-701796ca8521', 'Rua Harrison José Borges', 'residential', '[[-24.0430594,-52.3771784],[-24.0442045,-52.3761221]]'::jsonb, -24.0436319, -52.3766502, '6gdz0n', '2026-08-19.0'),
  ('gers:7ba2c82a-5151-49bb-a3be-576850f22046', 'Avenida Capitão Índio Bandeira', 'secondary', '[[-24.0436369,-52.3780029],[-24.0430641,-52.3772367]]'::jsonb, -24.0433505, -52.3776198, '6gdz0p', '2026-08-19.0'),
  ('gers:b8d3e42c-6626-4453-a17d-2cdd4b80c9b9', 'Rua Harrison José Borges', 'residential', '[[-24.0417903,-52.378327],[-24.0429072,-52.3772779]]'::jsonb, -24.0423487, -52.3778025, '6gdz0p', '2026-08-19.0'),
  ('gers:1d5dc9ca-85ee-478b-a389-266ed8ac5caa', 'Rua São Paulo', 'residential', '[[-24.0434716,-52.3751628],[-24.042321,-52.376222]]'::jsonb, -24.0428963, -52.3756924, '6gdz0p', '2026-08-19.0'),
  ('gers:917f7706-e31b-4ec6-bf60-d7a6b1142e32', 'Rua Brasil', 'residential', '[[-24.0437366,-52.3780421],[-24.0442646,-52.3776004]]'::jsonb, -24.0440006, -52.3778212, '6gdz0n', '2026-08-19.0'),
  ('gers:acc605e1-67a7-4dc9-aefc-3b9cddec4e12', 'Rua São Paulo', 'residential', '[[-24.0421902,-52.3763549],[-24.0410557,-52.3774026]]'::jsonb, -24.041623, -52.3768788, '6gdz0p', '2026-08-19.0'),
  ('gers:34e8d83a-1409-452f-a366-d2beb71c2f47', 'Avenida Irmãos Pereira', 'residential', '[[-24.0434716,-52.3751628],[-24.0442045,-52.3761221]]'::jsonb, -24.043838, -52.3756425, '6gdz0n', '2026-08-19.0'),
  ('gers:a0e61518-f01e-4335-b7e7-57c471c74e28', 'Rua Harrison José Borges', 'residential', '[[-24.0442045,-52.3761221],[-24.0443043,-52.3760218]]'::jsonb, -24.0442544, -52.3760719, '6gdz0n', '2026-08-19.0'),
  ('gers:30f3201b-af38-478f-b751-253c8ccb2083', 'Avenida Capitão Índio Bandeira', 'secondary', '[[-24.0422619,-52.3761841],[-24.0416104,-52.375356]]'::jsonb, -24.0419361, -52.37577, '6gdz0p', '2026-08-19.0'),
  ('gers:687f7982-b266-4e2a-aa03-3f55df7d542a', 'Avenida Capitão Índio Bandeira', 'secondary', '[[-24.0415222,-52.3754364],[-24.0421609,-52.3762665]]'::jsonb, -24.0418416, -52.3758514, '6gdz0p', '2026-08-19.0'),
  ('gers:39d2f50c-1c34-465e-9909-58e30507ce8a', 'Rua Brasil', 'residential', '[[-24.0424484,-52.379206],[-24.0436034,-52.3781344]]'::jsonb, -24.0430259, -52.3786702, '6gdz0p', '2026-08-19.0'),
  ('gers:90711487-c0b4-4cfd-9768-6d729e4061f6', 'Avenida Irmãos Pereira', 'residential', '[[-24.0442045,-52.3761221],[-24.0448814,-52.3770116]]'::jsonb, -24.044543, -52.3765669, '6gdz0n', '2026-08-19.0'),
  ('gers:eb83b978-3b1e-4d15-9425-cb38e69f87fa', 'Avenida Irmãos Pereira', 'residential', '[[-24.0443043,-52.3760218],[-24.0435643,-52.3750775]]'::jsonb, -24.0439343, -52.3755496, '6gdz0n', '2026-08-19.0'),
  ('gers:82fb3495-7427-41cf-a071-cb750d7d3d6e', 'Rua Brasil', 'residential', '[[-24.0443585,-52.3775137],[-24.0448814,-52.3770116]]'::jsonb, -24.04462, -52.3772627, '6gdz0n', '2026-08-19.0'),
  ('gers:75d3b8b2-fc23-43ff-a12f-bec9863c961a', 'Avenida Irmãos Pereira', 'residential', '[[-24.0449615,-52.3769173],[-24.0443043,-52.3760218]]'::jsonb, -24.0446329, -52.3764695, '6gdz0n', '2026-08-19.0'),
  ('gers:0ac516d2-3466-4c5f-b4bb-909525012a49', 'Rua São Paulo', 'residential', '[[-24.0435643,-52.3750775],[-24.0434716,-52.3751628]]'::jsonb, -24.043518, -52.3751202, '6gdz0p', '2026-08-19.0'),
  ('gers:24295a47-567d-4553-83a1-fe79a948d753', 'Avenida Manoel Mendes de Camargo', 'residential', '[[-24.0417903,-52.378327],[-24.0410557,-52.3774026]]'::jsonb, -24.041423, -52.3778648, '6gdz0p', '2026-08-19.0'),
  ('gers:6d4d96ba-5163-4f00-bb6d-c3259dc0ec90', 'Avenida Capitão Índio Bandeira', 'secondary', '[[-24.0437382,-52.3781202],[-24.044372,-52.3790001]]'::jsonb, -24.0440551, -52.3785601, '6gdz0n', '2026-08-19.0'),
  ('gers:9dcf2242-b453-48d5-868f-0c22b3599382', 'Rua Harrison José Borges', 'residential', '[[-24.0416955,-52.3784217],[-24.0417903,-52.378327]]'::jsonb, -24.0417429, -52.3783744, '6gdz0p', '2026-08-19.0'),
  ('gers:8ea5cf1d-c9d0-491c-afde-0343d6f4bd5a', 'Avenida Manoel Mendes de Camargo', 'residential', '[[-24.0424484,-52.379206],[-24.0417903,-52.378327]]'::jsonb, -24.0421194, -52.3787665, '6gdz0p', '2026-08-19.0'),
  ('gers:b73545b8-fe7d-4f93-86b5-509911cbd70e', 'Avenida Manoel Mendes de Camargo', 'residential', '[[-24.0409807,-52.3774715],[-24.0416955,-52.3784217]]'::jsonb, -24.0413381, -52.3779466, '6gdz0p', '2026-08-19.0'),
  ('gers:d9d3de6f-49c5-43c0-af1f-5de48efdde3c', 'Rua Brasil', 'residential', '[[-24.0448814,-52.3770116],[-24.0449615,-52.3769173]]'::jsonb, -24.0449215, -52.3769645, '6gdz0n', '2026-08-19.0'),
  ('gers:732f77c2-b4d2-4a53-a807-c685e51610f0', 'Rua Brasil', 'residential', '[[-24.0449615,-52.3769173],[-24.0448814,-52.3770116]]'::jsonb, -24.0449215, -52.3769645, '6gdz0n', '2026-08-19.0'),
  ('gers:e31543d0-8157-4a96-ac31-cc35b26bdf77', 'Avenida Manoel Mendes de Camargo', 'residential', '[[-24.0416955,-52.3784217],[-24.0423755,-52.3792686]]'::jsonb, -24.0420355, -52.3788452, '6gdz0p', '2026-08-19.0'),
  ('gers:e70e5280-a2d9-43e2-a2a9-265cc0a02d3d', 'Rua Mato Grosso', 'residential', '[[-24.0415222,-52.3754364],[-24.0416104,-52.375356]]'::jsonb, -24.0415663, -52.3753962, '6gdz0p', '2026-08-19.0'),
  ('gers:aa9a0d1a-bd4e-41c2-af2f-d5c3f0490606', 'Avenida Irmãos Pereira', 'residential', '[[-24.0427933,-52.3743065],[-24.0434716,-52.3751628]]'::jsonb, -24.0431325, -52.3747347, '6gdz0p', '2026-08-19.0'),
  ('gers:a3f63649-7b64-4dae-9c78-ce1d4b21d0e5', 'Rua São Paulo', 'residential', '[[-24.0410557,-52.3774026],[-24.0409807,-52.3774715]]'::jsonb, -24.0410182, -52.377437, '6gdz0p', '2026-08-19.0'),
  ('gers:20d0eba3-25ba-453c-89fd-f8cd2d35b023', 'Rua Mato Grosso', 'residential', '[[-24.0416104,-52.375356],[-24.0427933,-52.3743065]]'::jsonb, -24.0422018, -52.3748312, '6gdz0p', '2026-08-19.0'),
  ('gers:ab3dc70b-5f9a-41a1-b0c0-65d9f3b9836e', 'Avenida Irmãos Pereira', 'residential', '[[-24.0435643,-52.3750775],[-24.0429023,-52.3742003]]'::jsonb, -24.0432333, -52.3746389, '6gdz0p', '2026-08-19.0'),
  ('gers:30dc0848-93bb-4457-a3bd-0df1b93c0af2', 'Rua Brasil', 'residential', '[[-24.0423755,-52.3792686],[-24.0424484,-52.379206]]'::jsonb, -24.042412, -52.3792373, '6gdz0p', '2026-08-19.0'),
  ('gers:f3acea5f-c633-4ec8-be45-e8ac6357b2c7', 'Rua Mato Grosso', 'residential', '[[-24.0403517,-52.3765013],[-24.0415222,-52.3754364]]'::jsonb, -24.0409369, -52.3759688, '6gdz0p', '2026-08-19.0'),
  ('gers:15cef9b4-196d-4a99-8e91-a2a964cbe41b', 'Avenida Irmãos Pereira', 'residential', '[[-24.0448814,-52.3770116],[-24.045585,-52.3778946]]'::jsonb, -24.0452332, -52.3774531, '6gdz0n', '2026-08-19.0'),
  ('gers:517085d3-0cb8-42cc-ad10-2561d008039d', 'Rua Harrison José Borges', 'residential', '[[-24.0443043,-52.3760218],[-24.0454293,-52.3749454]]'::jsonb, -24.0448668, -52.3754836, '6gdz0n', '2026-08-19.0'),
  ('gers:cebbef12-df24-4795-a44f-dce9715ece45', 'Avenida Manoel Mendes de Camargo', 'residential', '[[-24.0410557,-52.3774026],[-24.0403517,-52.3765013]]'::jsonb, -24.0407037, -52.376952, '6gdz0p', '2026-08-19.0'),
  ('gers:9f8cdcf1-7864-4e0c-9e5b-a08f6105d07b', 'Avenida Irmãos Pereira', 'residential', '[[-24.0456606,-52.3778266],[-24.0449615,-52.3769173]]'::jsonb, -24.0453111, -52.3773719, '6gdz0n', '2026-08-19.0'),
  ('gers:55868ad7-9138-4718-97b5-22f735181108', 'Avenida Manoel Mendes de Camargo', 'residential', '[[-24.040272,-52.3765748],[-24.0409807,-52.3774715]]'::jsonb, -24.0406264, -52.3770231, '6gdz0p', '2026-08-19.0'),
  ('gers:2bf90432-456d-468b-88f8-f41859ec9ce3', 'Rua Francisco Albuquerque', 'residential', '[[-24.044372,-52.3790001],[-24.045585,-52.3778946]]'::jsonb, -24.0449785, -52.3784474, '6gdz0n', '2026-08-19.0'),
  ('gers:1b50d339-c248-4dbb-9925-4604cb281650', 'Rua São Paulo', 'residential', '[[-24.0447379,-52.3740415],[-24.0435643,-52.3750775]]'::jsonb, -24.0441511, -52.3745595, '6gdz0n', '2026-08-19.0'),
  ('gers:37d0d1ce-14dc-4c5e-8772-d265b284a2bb', 'Rua Mato Grosso', 'residential', '[[-24.0427933,-52.3743065],[-24.0429023,-52.3742003]]'::jsonb, -24.0428478, -52.3742534, '6gdz0p', '2026-08-19.0')
on conflict (id) do update set
  via = excluded.via,
  classe = excluded.classe,
  geometria = excluded.geometria,
  centroide_lat = excluded.centroide_lat,
  centroide_lng = excluded.centroide_lng,
  geohash_consulta = excluded.geohash_consulta,
  release = excluded.release;
