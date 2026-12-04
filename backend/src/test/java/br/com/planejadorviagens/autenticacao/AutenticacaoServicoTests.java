package br.com.planejadorviagens.autenticacao;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.time.Instant;
import java.util.Optional;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

import br.com.planejadorviagens.erro.RequisicaoInvalidaExcecao;
import br.com.planejadorviagens.usuario.Usuario;
import br.com.planejadorviagens.usuario.UsuarioRepositorio;

/** Teste unitário: banco e geração de token substituídos por mocks (Mockito). */
@ExtendWith(MockitoExtension.class)
class AutenticacaoServicoTests {

    /** Custo baixo do BCrypt só para o teste ficar rápido (o padrão da aplicação é 10). */
    private final PasswordEncoder codificador = new BCryptPasswordEncoder(4);

    @Mock
    private UsuarioRepositorio usuarioRepositorio;

    @Mock
    private TokenServico tokenServico;

    private AutenticacaoServico servico;

    @BeforeEach
    void preparar() {
        servico = new AutenticacaoServico(usuarioRepositorio, codificador, tokenServico);
    }

    private void tokenQualquer() {
        when(tokenServico.gerar(any())).thenReturn(new TokenServico.TokenGerado("token-de-teste", Instant.now()));
    }

    @Test
    void cadastrarNormalizaEmailENomeEGuardaSoOHashDaSenha() {
        when(usuarioRepositorio.existsByEmail("ana@teste.com")).thenReturn(false);
        when(usuarioRepositorio.saveAndFlush(any())).thenAnswer(chamada -> chamada.getArgument(0));
        tokenQualquer();

        servico.cadastrar(new CadastroRequisicao("  Ana  ", "  Ana@Teste.COM ", "senha-segura-1"));

        ArgumentCaptor<Usuario> gravado = ArgumentCaptor.forClass(Usuario.class);
        verify(usuarioRepositorio).saveAndFlush(gravado.capture());
        assertThat(gravado.getValue().getEmail()).isEqualTo("ana@teste.com");
        assertThat(gravado.getValue().getNome()).isEqualTo("Ana");
        assertThat(gravado.getValue().getSenhaHash()).isNotEqualTo("senha-segura-1");
        assertThat(codificador.matches("senha-segura-1", gravado.getValue().getSenhaHash())).isTrue();
    }

    @Test
    void cadastrarComEmailExistenteLancaConflito() {
        when(usuarioRepositorio.existsByEmail("ana@teste.com")).thenReturn(true);

        assertThatThrownBy(() -> servico.cadastrar(new CadastroRequisicao("Ana", "ana@teste.com", "senha-segura-1")))
                .isInstanceOf(EmailJaCadastradoExcecao.class);
        verify(usuarioRepositorio, never()).saveAndFlush(any());
    }

    @Test
    void cadastroSimultaneoComMesmoEmailViraConflito() {
        when(usuarioRepositorio.existsByEmail("ana@teste.com")).thenReturn(false);
        when(usuarioRepositorio.saveAndFlush(any())).thenThrow(new DataIntegrityViolationException(
                "ORA-00001: restricao exclusiva (PLANEJADOR.UK_USUARIO_EMAIL) violada"));

        assertThatThrownBy(() -> servico.cadastrar(new CadastroRequisicao("Ana", "ana@teste.com", "senha-segura-1")))
                .isInstanceOf(EmailJaCadastradoExcecao.class);
    }

    @Test
    void cadastrarComSenhaAcimaDe72BytesERecusado() {
        String senhaAcentuada = "é".repeat(40); // 40 caracteres, 80 bytes

        assertThatThrownBy(() -> servico.cadastrar(new CadastroRequisicao("Ana", "ana@teste.com", senhaAcentuada)))
                .isInstanceOf(RequisicaoInvalidaExcecao.class);
        verifyNoInteractions(usuarioRepositorio);
    }

    @Test
    void entrarComSenhaCorretaDevolveToken() {
        Usuario ana = Usuario.comSenha("Ana", "ana@teste.com", codificador.encode("senha-certa-1"));
        when(usuarioRepositorio.findByEmail("ana@teste.com")).thenReturn(Optional.of(ana));
        tokenQualquer();

        TokenResposta resposta = servico.entrar(new LoginRequisicao("  ANA@teste.com", "senha-certa-1"));

        assertThat(resposta.token()).isEqualTo("token-de-teste");
        assertThat(resposta.tipo()).isEqualTo("Bearer");
        assertThat(resposta.usuario().email()).isEqualTo("ana@teste.com");
    }

    @Test
    void entrarComSenhaErradaERecusado() {
        Usuario ana = Usuario.comSenha("Ana", "ana@teste.com", codificador.encode("senha-certa-1"));
        when(usuarioRepositorio.findByEmail("ana@teste.com")).thenReturn(Optional.of(ana));

        assertThatThrownBy(() -> servico.entrar(new LoginRequisicao("ana@teste.com", "senha-errada")))
                .isInstanceOf(CredenciaisInvalidasExcecao.class)
                .hasMessage("E-mail ou senha inválidos.");
        verify(tokenServico, never()).gerar(any());
    }

    @Test
    void entrarComEmailInexistenteDaAMesmaMensagemDeSenhaErrada() {
        when(usuarioRepositorio.findByEmail("ninguem@teste.com")).thenReturn(Optional.empty());

        assertThatThrownBy(() -> servico.entrar(new LoginRequisicao("ninguem@teste.com", "qualquer-senha")))
                .isInstanceOf(CredenciaisInvalidasExcecao.class)
                .hasMessage("E-mail ou senha inválidos.");
        verify(tokenServico, never()).gerar(any());
    }

    @Test
    void entrarComSenhaEmContaSoDoGoogleERecusado() {
        Usuario soGoogle = Usuario.comSenha("Bia", "bia@teste.com", null);
        when(usuarioRepositorio.findByEmail("bia@teste.com")).thenReturn(Optional.of(soGoogle));

        assertThatThrownBy(() -> servico.entrar(new LoginRequisicao("bia@teste.com", "qualquer-senha")))
                .isInstanceOf(CredenciaisInvalidasExcecao.class);
    }
}
