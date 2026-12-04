package br.com.planejadorviagens.usuario;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

public interface UsuarioRepositorio extends JpaRepository<Usuario, Long> {

    /** O e-mail é sempre gravado em minúsculas (CK_USUARIO_EMAIL_MINUSCULO). */
    Optional<Usuario> findByEmail(String email);

    boolean existsByEmail(String email);

    /** Usado pelo login de demonstração: usuários de um domínio, ex.: "@example.com". */
    List<Usuario> findByEmailEndingWith(String sufixo);
}
