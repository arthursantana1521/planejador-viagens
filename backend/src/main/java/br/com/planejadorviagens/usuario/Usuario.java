package br.com.planejadorviagens.usuario;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/**
 * Usuário do sistema (tabela USUARIO).
 * Pode ter senha (SENHA_HASH), conta Google (GOOGLE_ID) ou os dois; o banco
 * exige pelo menos um (CK_USUARIO_FORMA_LOGIN).
 */
@Entity
@Table(name = "USUARIO")
public class Usuario {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "ID")
    private Long id;

    @Column(name = "NOME", nullable = false, length = 100)
    private String nome;

    @Column(name = "EMAIL", nullable = false, length = 254)
    private String email;

    /** Hash BCrypt. Nunca a senha em texto. */
    @Column(name = "SENHA_HASH", length = 100)
    private String senhaHash;

    /** Claim "sub" do Google (login com Google, fase 2). */
    @Column(name = "GOOGLE_ID", length = 255)
    private String googleId;

    /** Exigido pelo JPA. */
    protected Usuario() {
    }

    public static Usuario comSenha(String nome, String email, String senhaHash) {
        Usuario usuario = new Usuario();
        usuario.nome = nome;
        usuario.email = email;
        usuario.senhaHash = senhaHash;
        return usuario;
    }

    public boolean temSenha() {
        return senhaHash != null;
    }

    public void definirSenhaHash(String senhaHash) {
        this.senhaHash = senhaHash;
    }

    public Long getId() {
        return id;
    }

    public String getNome() {
        return nome;
    }

    public String getEmail() {
        return email;
    }

    public String getSenhaHash() {
        return senhaHash;
    }

    public String getGoogleId() {
        return googleId;
    }
}
