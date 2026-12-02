# Planejador de Viagens

Planejador de viagens em grupo: roteiro por dia com mapa, registro e divisão de gastos entre participantes e dashboard de gastos.

> 🚧 Em desenvolvimento.

## Stack
- **Banco:** Oracle AI Database Free (PL/SQL, Oracle Spatial, window functions)
- **Back-end:** Java + Spring Boot (Spring Security + JWT)
- **Front-end:** React + Vite (Leaflet + OpenStreetMap)

## Estrutura
```
banco/      scripts SQL (DDL, packages, carga, consultas)
backend/    API Spring Boot
frontend/   aplicação React
docs/       decisões técnicas e lista de estudos
```

## Como a IA foi usada
Este projeto é construído com o Claude Code de forma conduzida: eu defino requisitos e decisões, a IA implementa, eu reviso e testo.
O registro está em [`docs/decisoes.md`](docs/decisoes.md) e [`docs/estudar.md`](docs/estudar.md).
Esta seção será detalhada ao longo do projeto (o que a IA fez, o que revisei, onde ela errou e como corrigi).
