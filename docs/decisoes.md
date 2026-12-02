# Registro de decisões técnicas

Formato: data — decisão — por quê.

## 02/12/2026 — Modelagem v1

### D01 — Banco Oracle AI Database Free, local
**Por quê:** gratuito, continua o que é visto na FIAP e permite usar recursos que diferenciam o projeto (PL/SQL, Spatial, window functions). Não haverá troca de banco.

### D02 — Dono da viagem fica em PARTICIPANTE
**O quê:** não existe coluna `id_dono` em VIAGEM; o dono é o participante com papel `DONO`.
**Por quê:** um único lugar para papéis (DONO/EDITOR/CONVIDADO). Um índice único baseado em função garante no máximo um dono por viagem.

### D03 — Sobreposição de horários e datas da atividade via trigger/procedure com lock
**Por quê:** o Oracle não tem constraint declarativa que compare linhas diferentes (sobreposição de intervalos). A validação fica no banco, com lock na viagem para evitar condição de corrida entre inserções simultâneas.

### D04 — Divisão de gastos igualitária e personalizada, sempre gravada em DIVISAO_GASTO
**Por quê:** gravar sempre as partes simplifica os cálculos de saldo (uma fonte só). O package de gastos valida que a soma das partes = valor do gasto.

### D05 — Locais: carga de exemplo + criação pela busca no mapa
**Por quê:** a demo precisa funcionar sem dependência externa; a busca via Nominatim/OpenStreetMap permite cadastrar novos locais com coordenadas reais.

### D06 — Moeda única (BRL) no MVP
**Por quê:** câmbio com histórico aumenta muito a complexidade; fica para evolução futura.

### D07 — Código específico do Oracle só nos scripts SQL
**Por quê:** manter o Java limpo e testável; CRUD simples via JPA e só as partes especiais chamam procedures/queries nativas, sempre pela camada de repository.

### D08 — Credenciais apenas em variáveis de ambiente
**Por quê:** segurança básica; nenhum segredo no código ou no histórico do git.
