package br.com.planejadorviagens.demo;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.util.List;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

import br.com.planejadorviagens.usuario.Usuario;
import br.com.planejadorviagens.usuario.UsuarioRepositorio;

@ExtendWith(MockitoExtension.class)
class InicializadorSenhaDemoTests {

    private final PasswordEncoder codificador = new BCryptPasswordEncoder(4);

    @Mock
    private UsuarioRepositorio usuarioRepositorio;

    private InicializadorSenhaDemo inicializador(String senha) {
        return new InicializadorSenhaDemo(new PropriedadesDemo(senha, "example.com"), usuarioRepositorio, codificador);
    }

    @Test
    void semDemoSenhaNaoMexeEmNinguem() {
        inicializador("").run(null);

        verifyNoInteractions(usuarioRepositorio);
    }

    @Test
    void comDemoSenhaOsUsuariosDoDominioPassamAEntrarComEla() {
        Usuario ana = Usuario.comSenha("Ana", "ana.souza@example.com", "SEM_SENHA_DEFINIDA");
        Usuario bruno = Usuario.comSenha("Bruno", "bruno.lima@example.com", "SEM_SENHA_DEFINIDA");
        when(usuarioRepositorio.findByEmailEndingWith("@example.com")).thenReturn(List.of(ana, bruno));

        inicializador("senha-da-demo-123").run(null);

        assertThat(codificador.matches("senha-da-demo-123", ana.getSenhaHash())).isTrue();
        assertThat(codificador.matches("senha-da-demo-123", bruno.getSenhaHash())).isTrue();
    }

    @Test
    void demoSenhaCurtaImpedeAApiDeSubir() {
        assertThatThrownBy(() -> inicializador("123").run(null))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("DEMO_SENHA");
        verifyNoInteractions(usuarioRepositorio);
    }
}
