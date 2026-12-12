-- Activate only after verifying exact served image files. No deletion of historical records.
begin;
insert into public.ls_portfolio(id,title,alt,caption,image_url,category,sort_order,status) values
('4c75656e-6365-4000-8001-000000000002'::uuid,'Detalhes delicados','Unhas · Detalhes delicados','Detalhes delicados','https://vyzo-studio.github.io/luence_space/assets/new-02.webp','Nail art',1,'published'),
('4c75656e-6365-4000-8001-000000000003'::uuid,'Francesinha suave','Unhas · Francesinha suave','Francesinha suave','https://vyzo-studio.github.io/luence_space/assets/new-03.webp','Clássico',2,'published'),
('4c75656e-6365-4000-8001-000000000004'::uuid,'Rosa natural','Unhas · Rosa natural','Rosa natural','https://vyzo-studio.github.io/luence_space/assets/new-04.webp','Delicado',3,'published'),
('4c75656e-6365-4000-8001-000000000005'::uuid,'Francesinha quadrada','Unhas · Francesinha quadrada','Francesinha quadrada','https://vyzo-studio.github.io/luence_space/assets/new-05.webp','Clássico',4,'published'),
('4c75656e-6365-4000-8001-000000000006'::uuid,'Rosa polido','Unhas · Rosa polido','Rosa polido','https://vyzo-studio.github.io/luence_space/assets/new-06.webp','Delicado',5,'published'),
('4c75656e-6365-4000-8001-000000000007'::uuid,'Vermelho vivo','Unhas · Vermelho vivo','Vermelho vivo','https://vyzo-studio.github.io/luence_space/assets/new-07.webp','Marcante',6,'published'),
('4c75656e-6365-4000-8001-000000000008'::uuid,'Reflexo metálico','Unhas · Reflexo metálico','Reflexo metálico','https://vyzo-studio.github.io/luence_space/assets/new-08.webp','Cromado',7,'published'),
('4c75656e-6365-4000-8001-000000000009'::uuid,'Branco perolado','Unhas · Branco perolado','Branco perolado','https://vyzo-studio.github.io/luence_space/assets/new-09.webp','Delicado',8,'published'),
('4c75656e-6365-4000-8001-000000000011'::uuid,'Vermelho profundo','Unhas · Vermelho profundo','Vermelho profundo','https://vyzo-studio.github.io/luence_space/assets/new-11.webp','Marcante',9,'published'),
('4c75656e-6365-4000-8001-000000000012'::uuid,'Pérola luminosa','Unhas · Pérola luminosa','Pérola luminosa','https://vyzo-studio.github.io/luence_space/assets/new-12.webp','Cromado',10,'published'),
('4c75656e-6365-4000-8001-000000000016'::uuid,'Rosa leve','Unhas · Rosa leve','Rosa leve','https://vyzo-studio.github.io/luence_space/assets/new-16.webp','Delicado',11,'published'),
('4c75656e-6365-4000-8001-000000000018'::uuid,'Nude brilhante','Unhas · Nude brilhante','Nude brilhante','https://vyzo-studio.github.io/luence_space/assets/new-18.webp','Clássico',12,'published')
on conflict(id) do nothing;
update public.ls_portfolio set status='archived' where id in('4c75656e-6365-4000-8000-000000000001','4c75656e-6365-4000-8000-000000000002','4c75656e-6365-4000-8000-000000000003','4c75656e-6365-4000-8000-000000000004','4c75656e-6365-4000-8000-000000000005','4c75656e-6365-4000-8000-000000000006','4c75656e-6365-4000-8000-000000000007','4c75656e-6365-4000-8000-000000000008') and status='published';
commit;
