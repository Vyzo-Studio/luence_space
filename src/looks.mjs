// Recovered treated photographs; no technical service attribution inferred.
export const initialLooks=Object.freeze([
  {
    "id": "4c75656e-6365-4000-8001-000000000002",
    "title": "Detalhes delicados",
    "category": "Nail art",
    "alt": "Unhas · Detalhes delicados",
    "caption": "Detalhes delicados",
    "image_url": "./assets/new-02.webp",
    "service_id": null,
    "sort_order": 1
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000003",
    "title": "Francesinha suave",
    "category": "Clássico",
    "alt": "Unhas · Francesinha suave",
    "caption": "Francesinha suave",
    "image_url": "./assets/new-03.webp",
    "service_id": null,
    "sort_order": 2
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000004",
    "title": "Rosa natural",
    "category": "Delicado",
    "alt": "Unhas · Rosa natural",
    "caption": "Rosa natural",
    "image_url": "./assets/new-04.webp",
    "service_id": null,
    "sort_order": 3
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000005",
    "title": "Francesinha quadrada",
    "category": "Clássico",
    "alt": "Unhas · Francesinha quadrada",
    "caption": "Francesinha quadrada",
    "image_url": "./assets/new-05.webp",
    "service_id": null,
    "sort_order": 4
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000006",
    "title": "Rosa polido",
    "category": "Delicado",
    "alt": "Unhas · Rosa polido",
    "caption": "Rosa polido",
    "image_url": "./assets/new-06.webp",
    "service_id": null,
    "sort_order": 5
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000007",
    "title": "Vermelho vivo",
    "category": "Marcante",
    "alt": "Unhas · Vermelho vivo",
    "caption": "Vermelho vivo",
    "image_url": "./assets/new-07.webp",
    "service_id": null,
    "sort_order": 6
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000008",
    "title": "Reflexo metálico",
    "category": "Cromado",
    "alt": "Unhas · Reflexo metálico",
    "caption": "Reflexo metálico",
    "image_url": "./assets/new-08.webp",
    "service_id": null,
    "sort_order": 7
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000009",
    "title": "Branco perolado",
    "category": "Delicado",
    "alt": "Unhas · Branco perolado",
    "caption": "Branco perolado",
    "image_url": "./assets/new-09.webp",
    "service_id": null,
    "sort_order": 8
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000011",
    "title": "Vermelho profundo",
    "category": "Marcante",
    "alt": "Unhas · Vermelho profundo",
    "caption": "Vermelho profundo",
    "image_url": "./assets/new-11.webp",
    "service_id": null,
    "sort_order": 9
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000012",
    "title": "Pérola luminosa",
    "category": "Cromado",
    "alt": "Unhas · Pérola luminosa",
    "caption": "Pérola luminosa",
    "image_url": "./assets/new-12.webp",
    "service_id": null,
    "sort_order": 10
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000016",
    "title": "Rosa leve",
    "category": "Delicado",
    "alt": "Unhas · Rosa leve",
    "caption": "Rosa leve",
    "image_url": "./assets/new-16.webp",
    "service_id": null,
    "sort_order": 11
  },
  {
    "id": "4c75656e-6365-4000-8001-000000000018",
    "title": "Nude brilhante",
    "category": "Clássico",
    "alt": "Unhas · Nude brilhante",
    "caption": "Nude brilhante",
    "image_url": "./assets/new-18.webp",
    "service_id": null,
    "sort_order": 12
  }
]);
export function localFavorites(){try{return new Set(JSON.parse(localStorage.getItem('luence.guest.looks')||'[]'))}catch{return new Set()}}
export function toggleLocal(id){const s=localFavorites();s.has(id)?s.delete(id):s.add(id);localStorage.setItem('luence.guest.looks',JSON.stringify([...s]));return s.has(id)}
export function getBrief(){try{return JSON.parse(sessionStorage.getItem('luence.style.brief')||'null')}catch{return null}}
export function saveBrief(b){sessionStorage.setItem('luence.style.brief',JSON.stringify(b))}
