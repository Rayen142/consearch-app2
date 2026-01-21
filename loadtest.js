import http from 'k6/http';
import { sleep, check } from 'k6';

export const options = {
  stages: [
    { duration: '10s', target: 20 },  // Pemanasan
    { duration: '30s', target: 500 }, // Serangan 500 user barengan (War Tiket)
    { duration: '10s', target: 0 },   // Selesai
  ],
};

export default function () {
  // Ganti ID dengan ID event yang ada di database kamu (misal ID 1)
  const url = 'http://localhost:3000/api/book/1';
  const params = {
    headers: {
      'Content-Type': 'application/json',
      // Jika butuh token, masukkan di sini. Untuk simulasi stress test awal
      // kamu bisa mematikan sementara middleware verifyToken di app.js
      'Authorization': 'Bearer YOUR_TOKEN_HERE', 
    },
  };
  
  const res = http.post(url, JSON.stringify({}), params);
  
  check(res, {
    'is status 200': (r) => r.status === 200,
    'is status 400': (r) => r.status === 400,
  });
  sleep(0.1); // Jeda sangat singkat untuk simulasi serangan brutal
}