from prefect import flow, task

@task
def say_hello(name: str) -> str:
    msg = f"Hello, {name}!"
    print(msg)
    return msg

@flow(name="hello-flow")
def main():
    say_hello("Raj")

if __name__ == "__main__":
    main()
