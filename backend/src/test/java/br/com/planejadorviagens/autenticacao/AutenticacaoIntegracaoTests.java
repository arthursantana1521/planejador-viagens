package br.com.planejadorviagens.autenticacao;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.transaction.annotation.Transactional;

import com.jayway.jsonpath.JsonPath;

/**
 * Teste de integração do fluxo de autenticação: requisições HTTP simuladas (MockMvc)
 * passando por toda a aplicação (segurança, validação, service, banco Oracle real).
 * Cada teste roda numa transação desfeita no final: nada fica gravado no banco.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("teste")
@Transactional
class AutenticacaoIntegracaoTests {

    private static final String CADASTRO_VALIDO = """
            {"nome": "Teste Integracao", "email": "Integracao@Teste.com", "senha": "senha-segura-123"}
            """;

    @Autowired
    private MockMvc mvc;

    private ResultActions postarJson(String rota, String corpo) throws Exception {
        return mvc.perform(post(rota).contentType(MediaType.APPLICATION_JSON).content(corpo));
    }

    private String cadastrarEObterToken() throws Exception {
        String resposta = postarJson("/api/autenticacao/cadastro", CADASTRO_VALIDO)
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        return JsonPath.read(resposta, "$.token");
    }

    @Test
    void cadastroDevolveTokenQueDaAcessoAoUsuarioAtual() throws Exception {
        postarJson("/api/autenticacao/cadastro", CADASTRO_VALIDO)
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.tipo").value("Bearer"))
                .andExpect(jsonPath("$.token").isNotEmpty())
                .andExpect(jsonPath("$.expiraEm").isNotEmpty())
                .andExpect(jsonPath("$.usuario.email").value("integracao@teste.com"));
    }

    @Test
    void usuarioAtualComTokenDevolveOsDadosSemSenha() throws Exception {
        String token = cadastrarEObterToken();

        mvc.perform(get("/api/usuarios/atual").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.nome").value("Teste Integracao"))
                .andExpect(jsonPath("$.email").value("integracao@teste.com"))
                .andExpect(jsonPath("$.senhaHash").doesNotExist())
                .andExpect(jsonPath("$.googleId").doesNotExist());
    }

    @Test
    void loginComSenhaCertaDevolveToken() throws Exception {
        cadastrarEObterToken();

        postarJson("/api/autenticacao/login", """
                {"email": "integracao@teste.com", "senha": "senha-segura-123"}
                """)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.token").isNotEmpty());
    }

    @Test
    void cadastroComEmailRepetidoDevolve409() throws Exception {
        cadastrarEObterToken();

        postarJson("/api/autenticacao/cadastro", CADASTRO_VALIDO)
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.detail").value("Já existe uma conta com este e-mail."));
    }

    @Test
    void cadastroInvalidoDevolve400DizendoQuaisCamposFalharam() throws Exception {
        postarJson("/api/autenticacao/cadastro", """
                {"nome": "", "email": "sem-arroba", "senha": "123"}
                """)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.campos.nome").exists())
                .andExpect(jsonPath("$.campos.email").value("E-mail inválido."))
                .andExpect(jsonPath("$.campos.senha").exists());
    }

    @Test
    void emailSemPontoNoDominioERecusadoAntesDeChegarNoBanco() throws Exception {
        postarJson("/api/autenticacao/cadastro", """
                {"nome": "Ana", "email": "ana@localhost", "senha": "senha-segura-123"}
                """)
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.campos.email").value("E-mail inválido."));
    }

    @Test
    void loginComSenhaErradaDevolve401ComMensagemGenerica() throws Exception {
        cadastrarEObterToken();

        postarJson("/api/autenticacao/login", """
                {"email": "integracao@teste.com", "senha": "senha-errada-123"}
                """)
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.detail").value("E-mail ou senha inválidos."));
    }

    @Test
    void loginComEmailInexistenteDevolveAMesmaMensagem() throws Exception {
        postarJson("/api/autenticacao/login", """
                {"email": "ninguem-aqui@teste.com", "senha": "qualquer-senha"}
                """)
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.detail").value("E-mail ou senha inválidos."));
    }

    @Test
    void rotaProtegidaSemTokenDevolve401() throws Exception {
        mvc.perform(get("/api/usuarios/atual"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void tokenAdulteradoDevolve401() throws Exception {
        String token = cadastrarEObterToken();
        String adulterado = token.substring(0, token.length() - 3) + (token.endsWith("AAA") ? "BBB" : "AAA");

        mvc.perform(get("/api/usuarios/atual").header("Authorization", "Bearer " + adulterado))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void healthEPublico() throws Exception {
        mvc.perform(get("/actuator/health"))
                .andExpect(status().isOk());
    }
}
