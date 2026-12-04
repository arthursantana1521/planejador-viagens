package br.com.planejadorviagens;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

/**
 * Teste de integração: precisa do Oracle rodando e do backend/.env preenchido.
 * Confere que a aplicação sobe e conecta do jeito combinado (D29).
 */
@SpringBootTest
@ActiveProfiles("teste")
class ConexaoBancoTests {

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @Test
    void conectaComoUsuarioDaAplicacao() {
        String usuario = jdbcTemplate.queryForObject("SELECT USER FROM DUAL", String.class);

        assertThat(usuario).isEqualTo("PLANEJADOR_APP");
    }

    @Test
    void usaSchemaDoProjetoComoPadrao() {
        String schema = jdbcTemplate.queryForObject(
                "SELECT SYS_CONTEXT('USERENV', 'CURRENT_SCHEMA') FROM DUAL", String.class);

        assertThat(schema).isEqualTo("PLANEJADOR");
    }

    @Test
    void enxergaTabelasSemPrefixoDeSchema() {
        Integer categorias = jdbcTemplate.queryForObject("SELECT COUNT(*) FROM CATEGORIA_GASTO", Integer.class);

        assertThat(categorias).isNotNull();
    }
}
