#!/usr/bin/env python3
"""Copies MacPorts/Homebrew dylibs into the app so it runs on Macs without them.

Usage: bundle-libs.py LIBDIR [--libs DYLIB...] [--plugins PLUGDIR DYLIB...] [--fix FILE...]
  --libs     libraries to copy into LIBDIR (with all their external dependencies)
  --plugins  GStreamer plugins: copied into PLUGDIR, their dependencies go into LIBDIR
  --fix      files already in the app (Wine unix libs, helper programs): only their
             references to external libraries are redirected to LIBDIR
Every external reference (/opt/local, /usr/local, @rpath) becomes an @loader_path path.
"""
import os
import shutil
import subprocess
import sys

EXTERNAL_ROOTS = ('/opt/local/', '/usr/local/')
RPATH_DIRS = ('/opt/local/lib', '/usr/local/lib')


def run(*cmd):
    subprocess.run(cmd, check=True, stderr=subprocess.DEVNULL)


def ident(path):
    """The install name of a dylib (None for programs and bundles)."""
    out = subprocess.run(['otool', '-D', path], capture_output=True, text=True, check=True).stdout.splitlines()
    return out[1].strip() if len(out) > 1 else None


def deps(path):
    out = subprocess.run(['otool', '-L', path], capture_output=True, text=True, check=True).stdout
    own = ident(path)
    return [d for d in (line.strip().split(' (')[0] for line in out.splitlines()[1:]) if d != own]


def rpaths(path):
    out = subprocess.run(['otool', '-l', path], capture_output=True, text=True, check=True).stdout.splitlines()
    return [out[i + 2].split()[1] for i, line in enumerate(out)
            if line.strip() == 'cmd LC_RPATH' and i + 2 < len(out)]


def resolve(ref):
    """Real file for an external reference, or None if it is a system library."""
    if ref.startswith('@rpath/'):
        for d in RPATH_DIRS:
            cand = os.path.join(d, ref[len('@rpath/'):])
            if os.path.exists(cand):
                return os.path.realpath(cand)
        return None
    if ref.startswith(EXTERNAL_ROOTS):
        return os.path.realpath(ref)
    return None


def main():
    args = sys.argv[1:]
    libdir = os.path.abspath(args.pop(0))
    libs, plugins, fixes, plugdir, mode = [], [], [], None, None
    while args:
        a = args.pop(0)
        if a in ('--libs', '--fix'):
            mode = a
        elif a == '--plugins':
            mode, plugdir = a, os.path.abspath(args.pop(0))
        elif mode == '--libs':
            libs.append(a)
        elif mode == '--plugins':
            plugins.append(a)
        elif mode == '--fix':
            fixes.append(a)
        else:
            sys.exit(f'unexpected argument {a}')

    os.makedirs(libdir, exist_ok=True)
    if plugdir:
        os.makedirs(plugdir, exist_ok=True)

    # every file that ends up in the app, with where it came from
    files = {}  # destination -> source (None: already in place)
    for p in plugins:
        files[os.path.join(plugdir, os.path.basename(p))] = os.path.realpath(p)
    for f in fixes:
        files[os.path.abspath(f)] = None
    todo = list(libs)
    for dst, src in list(files.items()):
        todo += [d for d in deps(src or dst) if resolve(d)]

    seen = set()
    while todo:
        ref = todo.pop()
        src = resolve(ref) or os.path.realpath(ref)
        name = os.path.basename(ref)
        if name in seen:
            continue
        seen.add(name)
        files[os.path.join(libdir, name)] = src
        todo += [d for d in deps(src) if resolve(d)]

    for dst, src in files.items():
        if src:
            shutil.copyfile(src, dst)
            os.chmod(dst, 0o755)
        here = os.path.dirname(dst)
        cmd = ['install_name_tool']
        if src and ident(dst):
            cmd += ['-id', '@loader_path/' + os.path.basename(dst)]
        for d in deps(src or dst):
            if resolve(d):
                rel = os.path.relpath(libdir, here)
                target = os.path.basename(d) if rel == '.' else f'{rel}/{os.path.basename(d)}'
                cmd += ['-change', d, '@loader_path/' + target]
        for rp in rpaths(dst):
            if rp.startswith(EXTERNAL_ROOTS):
                cmd += ['-delete_rpath', rp]
        if len(cmd) > 1:
            run(*cmd, dst)
        subprocess.run(['strip', '-S', dst], stderr=subprocess.DEVNULL)
        run('codesign', '--force', '-s', '-', dst)
        left = [d for d in deps(dst) if resolve(d)]
        if left:
            sys.exit(f'{dst}: external dependencies left: {left}')

    n_libs = sum(1 for d in files if d.startswith(libdir + os.sep))
    print(f'   {n_libs} libraries, {len(plugins)} GStreamer plugins, {len(fixes)} files relinked')


if __name__ == '__main__':
    main()
