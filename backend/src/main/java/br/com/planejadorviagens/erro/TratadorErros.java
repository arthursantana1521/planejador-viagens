package br.com.planejadorviagens.erro;

import java.util.LinkedHashMap;
import java.util.Map;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.AuthenticationException;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.WebRequest;
import org.springframework.web.servlet.mvc.method.annotation.ResponseEntityExceptionHandler;

/**
 * Transforma exceções em respostas de erro padronizadas (RFC 9457, ProblemDetail).
 * Formato: {"type", "title", "status", "detail", "instance"} + "campos" em erros de validação.
 */
@RestControllerAdvice
public class TratadorErros extends ResponseEntityExceptionHandler {

    private static final Logger LOG = LoggerFactory.getLogger(TratadorErros.class);

    @ExceptionHandler(ExcecaoDeNegocio.class)
    public ProblemDetail tratarNegocio(ExcecaoDeNegocio excecao) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(excecao.status(), excecao.getMessage());
        problema.setTitle(excecao.status().getReasonPhrase());
        return problema;
    }

    /** Erros de @Valid: devolve qual campo falhou e por quê. */
    @Override
    protected ResponseEntity<Object> handleMethodArgumentNotValid(MethodArgumentNotValidException excecao,
            HttpHeaders cabecalhos, HttpStatusCode status, WebRequest requisicao) {
        Map<String, String> campos = new LinkedHashMap<>();
        for (FieldError erro : excecao.getBindingResult().getFieldErrors()) {
            campos.putIfAbsent(erro.getField(), erro.getDefaultMessage());
        }
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, "Dados inválidos.");
        problema.setTitle(HttpStatus.BAD_REQUEST.getReasonPhrase());
        problema.setProperty("campos", campos);
        return ResponseEntity.badRequest().body(problema);
    }

    /** Sem permissão para a ação (ex.: CONVIDADO tentando editar). */
    @ExceptionHandler(AccessDeniedException.class)
    public ProblemDetail tratarAcessoNegado(AccessDeniedException excecao) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(HttpStatus.FORBIDDEN,
                "Você não tem permissão para esta ação.");
        problema.setTitle(HttpStatus.FORBIDDEN.getReasonPhrase());
        return problema;
    }

    @ExceptionHandler(AuthenticationException.class)
    public ProblemDetail tratarNaoAutenticado(AuthenticationException excecao) {
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(HttpStatus.UNAUTHORIZED, "Autenticação necessária.");
        problema.setTitle(HttpStatus.UNAUTHORIZED.getReasonPhrase());
        return problema;
    }

    /** Qualquer erro não previsto: registra no log e responde sem expor detalhes internos. */
    @ExceptionHandler(Exception.class)
    public ProblemDetail tratarInesperado(Exception excecao) {
        LOG.error("Erro inesperado", excecao);
        ProblemDetail problema = ProblemDetail.forStatusAndDetail(HttpStatus.INTERNAL_SERVER_ERROR,
                "Erro interno. Tente novamente mais tarde.");
        problema.setTitle(HttpStatus.INTERNAL_SERVER_ERROR.getReasonPhrase());
        return problema;
    }
}
