// Draws Josh and Jeet on a phone's graphics chip, off the screen, and times
// it. tool/time_buddies.py builds it, sends it to the phone and runs it.
#include <EGL/egl.h>
#include <GLES3/gl31.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

enum { HEAD = 7, ROWS = 32, WARM = 12, TIMES = 24 };

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1e3 + t.tv_nsec / 1e6;
}

static int order(const void *a, const void *b) {
  double x = *(const double *)a, y = *(const double *)b;
  return x < y ? -1 : x > y;
}

static char *read_all(const char *path) {
  FILE *f = fopen(path, "rb");
  if (!f) {
    printf("can't open %s\n", path);
    exit(1);
  }
  fseek(f, 0, SEEK_END);
  long size = ftell(f);
  rewind(f);
  char *text = malloc(size + 1);
  fread(text, 1, size, f);
  text[size] = 0;
  fclose(f);
  return text;
}

static GLuint compile(GLenum kind, const char *code) {
  GLuint shader = glCreateShader(kind);
  glShaderSource(shader, 1, &code, 0);
  glCompileShader(shader);
  GLint fine;
  glGetShaderiv(shader, GL_COMPILE_STATUS, &fine);
  if (!fine) {
    char log[4000];
    glGetShaderInfoLog(shader, sizeof log, 0, log);
    printf("doesn't compile: %s\n", log);
    exit(1);
  }
  return shader;
}

// time_buddies FOLDER: moments.txt in it names a version of the drawing code,
// a size in pixels and its numbers on each line; light.rgba is the light.
int main(int count, char **args) {
  if (count < 2 || chdir(args[1])) return 1;
  EGLDisplay display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
  eglInitialize(display, 0, 0);
  EGLint want[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE, 0x40, EGL_NONE};
  EGLConfig config;
  EGLint found = 0;
  eglChooseConfig(display, want, &config, 1, &found);
  EGLint version[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
  EGLint tiny[] = {EGL_WIDTH, 16, EGL_HEIGHT, 16, EGL_NONE};
  EGLContext context = eglCreateContext(display, config, EGL_NO_CONTEXT, version);
  EGLSurface surface = eglCreatePbufferSurface(display, config, tiny);
  if (!eglMakeCurrent(display, surface, surface, context)) {
    printf("no graphics here\n");
    return 1;
  }
  printf("%s\n", glGetString(GL_RENDERER));

  char *light = read_all("light.rgba");
  GLuint pictures[2], corners;
  glGenVertexArrays(1, &corners);
  glBindVertexArray(corners);
  glGenTextures(2, pictures);
  glBindTexture(GL_TEXTURE_2D, pictures[0]);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, ((int *)light)[0], ((int *)light)[1], 0, GL_RGBA, GL_UNSIGNED_BYTE, light + 8);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

  char built[64] = "";
  GLuint program = 0;
  char *left = read_all("moments.txt"), *line;
  while ((line = strsep(&left, "\n")) && *line) {
    char name[64], code[64];
    int w, h, at;
    sscanf(line, "%63s %63s %d %d%n", name, code, &w, &h, &at);
    float n[HEAD + ROWS * 4];
    char *next = line + at;
    for (int i = 0; i < HEAD + ROWS * 4; i++) n[i] = strtof(next, &next);

    if (strcmp(code, built)) {
      strcpy(built, code);
      double start = now();
      char path[80];
      snprintf(path, sizeof path, "%s.frag", code);
      program = glCreateProgram();
      glAttachShader(program, compile(GL_VERTEX_SHADER, "#version 310 es\nvoid main() { gl_Position = vec4(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0, 0.0, 1.0); }"));
      glAttachShader(program, compile(GL_FRAGMENT_SHADER, read_all(path)));
      glLinkProgram(program);
      glUseProgram(program);
      printf("%s builds in %.0f ms\n", code, now() - start);
    }
    glBindTexture(GL_TEXTURE_2D, pictures[1]);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0);
    GLuint target;
    glGenFramebuffers(1, &target);
    glBindFramebuffer(GL_FRAMEBUFFER, target);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, pictures[1], 0);
    glBindTexture(GL_TEXTURE_2D, pictures[0]);
    glViewport(0, 0, w, h);
    glUniform1f(glGetUniformLocation(program, "uHigh"), h);
    glUniform2f(glGetUniformLocation(program, "uOrigin"), n[0], n[1]);
    const char *rest[] = {"uMetre", "uPixel", "uClip", "uShadow", "uAlpha"};
    for (int i = 0; i < 5; i++) glUniform1f(glGetUniformLocation(program, rest[i]), n[2 + i]);
    glUniform4fv(glGetUniformLocation(program, "U"), ROWS, n + HEAD);

    double took[TIMES];
    for (int i = -WARM; i < TIMES; i++) {
      double start = now();
      glDrawArrays(GL_TRIANGLES, 0, 3);
      glFinish();
      if (i >= 0) took[i] = now() - start;
    }
    qsort(took, TIMES, sizeof *took, order);
    printf("%-14s %5dx%-5d %6.1f ms\n", name, w, h, took[TIMES / 2]);

    char path[80];
    snprintf(path, sizeof path, "%s.rgba", name);
    FILE *f = fopen(path, "wb");
    char *drawn = malloc(w * h * 4);
    glReadPixels(0, 0, w, h, GL_RGBA, GL_UNSIGNED_BYTE, drawn);
    fwrite(&w, 4, 1, f);
    fwrite(&h, 4, 1, f);
    fwrite(drawn, 4, w * h, f);
    fclose(f);
    free(drawn);
    glDeleteFramebuffers(1, &target);
    // The chip slows down when it's kept busy, so it gets a breather.
    usleep(500000);
  }
  eglTerminate(display);
  return 0;
}
